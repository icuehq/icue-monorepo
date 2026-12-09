import 'dart:async';

import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_cashfree_pg_sdk/api/cferrorresponse/cferrorresponse.dart';
import 'package:get_it/get_it.dart';
import 'package:icue_firebase/icue_firebase.dart';
import 'package:icue_payments/src/models/payment_checkout.dart';
import 'package:icue_payments/src/models/payment_option.dart';
import 'package:icue_payments/src/models/payment_outcome.dart';
import 'package:icue_payments/src/providers/payment_controller.dart';
import 'package:icue_payments/src/services/cashfree_gateway.dart';
import 'package:icue_payments/src/services/pending_order_store.dart';
import 'package:icue_payments/src/ui/widgets/checkout_step_view.dart';
import 'package:icue_payments/src/ui/widgets/payment_failure_card.dart';
import 'package:icue_payments/src/ui/widgets/payment_loading_card.dart';
import 'package:icue_payments/src/ui/widgets/payment_pending_card.dart';
import 'package:icue_payments/src/ui/widgets/payment_success_card.dart';
import 'package:icue_ui/icue_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:parent_l10n/parent_l10n.dart';

enum _PaymentStatus { selectOption, loading, success, failure, pending }

/// 2-step online checkout: select payment method, launch Cashfree, verify
/// status on the server, and show the receipt, pending state or recovery
/// options. The server decides the outcome, never the gateway callback.
class PaymentPage extends StatefulWidget {
  const PaymentPage({
    required this.checkout,
    required this.summaryBuilder,
    this.contextLabel,
    this.receiptRows = const <(String, String)>[],
    this.successMessage,
    this.successActionLabel,
    this.onSuccessAction,
    this.onHistoryAction,
    this.onCloseSuccess,
    this.pendingOrders,
    super.key,
  });

  final PaymentCheckout checkout;
  final PaymentSummaryBuilder summaryBuilder;
  final String? contextLabel;
  final List<(String, String)> receiptRows;
  final String? successMessage;
  final String? successActionLabel;
  final VoidCallback? onSuccessAction;
  final VoidCallback? onHistoryAction;
  final VoidCallback? onCloseSuccess;
  final PendingOrderStore? pendingOrders;

  @override
  State<PaymentPage> createState() => _PaymentPageState();
}

class _PaymentPageState extends State<PaymentPage> {
  static const _settleDelays = [
    Duration(seconds: 2),
    Duration(seconds: 3),
    Duration(seconds: 5),
  ];

  /// How long the gateway gets before "Check payment status" is offered.
  static const _statusCheckDelay = Duration(seconds: 10);

  /// After returning from the gateway, how long its own callback gets before
  /// the server is asked.
  static const _resumeGrace = Duration(seconds: 3);

  final _gateway = CashfreeGateway();
  late final AppLifecycleListener _lifecycle;
  Timer? _statusTimer;
  bool _statusCheckVisible = false;
  late final PaymentController _controller;

  _PaymentStatus _status = _PaymentStatus.selectOption;
  PaymentOption _selectedOption = PaymentOption.upi;
  String? _activeOrderId;
  String? _activeSessionId;
  bool _starting = false;
  bool _awaitingGateway = false;
  bool _gatewaySucceeded = false;
  String? _displayOrderId;
  String? _errorMessage;
  PaymentLoadingPhase _loadingPhase = PaymentLoadingPhase.connecting;
  DateTime? _paymentSuccessTimestamp;

  @override
  void initState() {
    super.initState();
    _controller = PaymentController(
      widget.checkout,
      widget.pendingOrders ?? GetIt.instance<PendingOrderStore>(),
    );
    // errors:ok Cashfree SDK callback, logged inside _onError.
    _gateway.setCallbacks(onSuccess: _onSuccess, onError: _onError);
    _lifecycle = AppLifecycleListener(onResume: _onResume);

    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (widget.checkout.hasFees && !_controller.chargesReady) {
        _controller.loadCharges();
      }
    });
  }

  @override
  void dispose() {
    _statusTimer?.cancel();
    _lifecycle.dispose();
    _controller.dispose();
    super.dispose();
  }

  String _friendlyError(String? sdkMessage) {
    final l10n = ParentLocalizations.of(context);
    if (sdkMessage == null || sdkMessage.trim().isEmpty) {
      return l10n.paymentUnexpectedError;
    }
    final low = sdkMessage.toLowerCase();
    if (low.contains('cancelled') ||
        low.contains('canceled') ||
        low.contains('back')) {
      return l10n.paymentCancelledSelectMethod;
    }
    return l10n.paymentCouldNotBeProcessed(sdkMessage);
  }

  /// The SDK sometimes never calls back when the parent comes back from a UPI
  /// app. Offer the manual check, and make it themselves if nothing arrives.
  void _onResume() {
    if (!mounted || !_awaitingGateway) return;
    setState(() => _statusCheckVisible = true);
    _statusTimer?.cancel();
    _statusTimer = Timer(_resumeGrace, () {
      final orderId = _activeOrderId;
      if (mounted && _awaitingGateway && orderId != null) _resolve(orderId);
    });
  }

  Future<void> _onSuccess(String orderId) async {
    CrashlyticsService.instance.log('payment: success order=$orderId');
    _gatewaySucceeded = true;
    await _resolve(orderId);
  }

  Future<void> _onError(CFErrorResponse error, String orderId) async {
    CrashlyticsService.instance.log(
      'payment: error order=$orderId code=${error.getCode()} ${error.getMessage()}',
    );
    String? message;
    if (mounted) {
      final code = error.getCode();
      message =
          code != null &&
              (code.toUpperCase().contains('CANCEL') || code == '1004')
          ? ParentLocalizations.of(context).paymentCancelledSelectMethod
          : _friendlyError(error.getMessage());
    }
    // The money may have moved even so; SDK exceptions carry no real order id.
    await _resolve(_activeOrderId ?? orderId, errorMessage: message);
  }

  /// Asks the server how [orderId] ended and shows it.
  Future<void> _resolve(String orderId, {String? errorMessage}) async {
    if (mounted) {
      if (_status == _PaymentStatus.success) return;
      setState(() {
        _status = _PaymentStatus.loading;
        _awaitingGateway = false;
        _loadingPhase = PaymentLoadingPhase.verifying;
        _displayOrderId = orderId;
      });
    }

    // Runs even when the page is gone, so the server hears about the payment.
    final outcome = await _controller.verifyOrder(
      orderId,
      retryAfter: _gatewaySucceeded ? _settleDelays : const <Duration>[],
    );
    if (!mounted) return;
    switch (outcome) {
      case PaymentOutcome.paid:
        _showSuccess(orderId);
      case PaymentOutcome.failed:
        _activeOrderId = null;
        _activeSessionId = null;
        _showFailure(errorMessage);
      case PaymentOutcome.open when !_gatewaySucceeded:
        _showFailure(errorMessage);
      case PaymentOutcome.open || PaymentOutcome.pending:
        setState(() => _status = _PaymentStatus.pending);
    }
  }

  void _showSuccess(String orderId) {
    setState(() {
      _status = _PaymentStatus.success;
      _displayOrderId = orderId;
      _paymentSuccessTimestamp = DateTime.now();
    });
    unawaited(HapticFeedback.heavyImpact());
  }

  void _showFailure(String? message) {
    setState(() {
      _status = _PaymentStatus.failure;
      _errorMessage = message;
    });
    unawaited(HapticFeedback.heavyImpact());
  }

  Future<void> _startPayment() async {
    if (_starting || !mounted) return;
    _starting = true;
    try {
      await _pay();
    } finally {
      _starting = false;
    }
  }

  Future<void> _pay() async {
    final l10n = ParentLocalizations.of(context);
    setState(() {
      _status = _PaymentStatus.loading;
      _awaitingGateway = false;
      _loadingPhase = PaymentLoadingPhase.connecting;
      _errorMessage = null;
    });

    // Retrying: the order may have been paid or have died since.
    final retried = _activeOrderId;
    if (retried != null && _activeSessionId != null) {
      final outcome = await _controller.verifyOrder(retried);
      if (!mounted) return;
      switch (outcome) {
        case PaymentOutcome.paid:
          _showSuccess(retried);
          return;
        case PaymentOutcome.pending:
          setState(() {
            _status = _PaymentStatus.pending;
            _displayOrderId = retried;
          });
          return;
        case PaymentOutcome.failed:
          _activeOrderId = null;
          _activeSessionId = null;
        case PaymentOutcome.open:
          break;
      }
    }

    if (_activeOrderId == null || _activeSessionId == null) {
      if (widget.checkout.amount <= 0) {
        _showFailure(l10n.missingOrderDetails);
        return;
      }
      if (await _blockedByPendingOrder()) return;
      if (!mounted) return;
      final session = await _controller.createOrder(_selectedOption);
      if (!mounted) return;
      if (session == null) {
        _showFailure(l10n.unableToCreateOrder);
        return;
      }
      _activeOrderId = session.orderId;
      _activeSessionId = session.sessionId;
    }
    _launchGateway(_activeOrderId!, _activeSessionId!);
  }

  /// An earlier order the server cannot settle yet may still have taken the
  /// money, so its pending screen is shown instead of starting another order.
  /// Settled or open earlier orders never block a new payment.
  Future<bool> _blockedByPendingOrder() async {
    final earlier = await _controller.unsettledOrder();
    if (!mounted) return true;
    if (earlier?.outcome != PaymentOutcome.pending) return false;
    setState(() {
      _status = _PaymentStatus.pending;
      _activeOrderId = earlier!.orderId;
      _activeSessionId = null;
      _displayOrderId = earlier.orderId;
    });
    return true;
  }

  void _launchGateway(String orderId, String sessionId) {
    final l10n = ParentLocalizations.of(context);
    // The SDK can fail without calling back; this offers a way out.
    setState(() {
      _gatewaySucceeded = false;
      _awaitingGateway = true;
      _statusCheckVisible = false;
    });
    _statusTimer?.cancel();
    _statusTimer = Timer(_statusCheckDelay, () {
      if (mounted && _awaitingGateway) {
        setState(() => _statusCheckVisible = true);
      }
    });
    final error = _gateway.startPayment(
      orderId: orderId,
      sessionId: sessionId,
      fallbackErrorMessage: l10n.paymentCouldNotStart,
    );
    if (error != null) {
      _abandonOrder(error);
    }
  }

  /// The gateway never opened, so nothing can have been paid on this order.
  void _abandonOrder(String message) {
    unawaited(_controller.forgetOrder());
    _activeOrderId = null;
    _activeSessionId = null;
    _awaitingGateway = false;
    _showFailure(message);
  }

  /// Leaving an order behind is safe: the controller remembers it and warns
  /// before another one is created.
  void _dropOrder() {
    _activeOrderId = null;
    _activeSessionId = null;
  }

  num get _effectiveAmount =>
      _controller.chargeFor(_selectedOption)?.total ?? widget.checkout.amount;

  @override
  Widget build(BuildContext context) {
    final l10n = ParentLocalizations.of(context);
    final isSelectStep = _status == _PaymentStatus.selectOption;

    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) {
        final body = switch (_status) {
          _PaymentStatus.selectOption => CheckoutStepView(
            key: const ValueKey('select'),
            baseAmount: widget.checkout.amount,
            summaryBuilder: widget.summaryBuilder,
            selectedOption: _selectedOption,
            charges: _controller.currentCharges,
            chargesReady: _controller.chargesReady,
            chargesFailed: _controller.chargesFailed,
            onRetryCharges: _controller.loadCharges,
            onSelectOption: (option) {
              HapticFeedback.selectionClick();
              setState(() {
                _selectedOption = option;
                _dropOrder();
              });
            },
            onProceed: _startPayment,
          ),
          _PaymentStatus.loading => PaymentLoadingCard(
            key: const ValueKey('loading'),
            phase: _loadingPhase,
            amount: _effectiveAmount,
            onCheckStatus: _awaitingGateway && _statusCheckVisible
                ? () => _resolve(_activeOrderId!)
                : null,
          ),
          _PaymentStatus.pending => PaymentPendingCard(
            key: const ValueKey('pending'),
            orderId: _displayOrderId,
            onCheckStatus: () => _resolve(_displayOrderId!),
            onViewHistory: widget.onHistoryAction,
            onClose: () => Navigator.of(context).pop(false),
          ),
          _PaymentStatus.success => PaymentSuccessCard(
            key: const ValueKey('success'),
            orderId: _displayOrderId,
            amount: _effectiveAmount,
            paymentOption: _selectedOption,
            timestamp: _paymentSuccessTimestamp ?? DateTime.now(),
            receiptRows: widget.receiptRows,
            message: widget.successMessage,
            actionLabel: widget.successActionLabel,
            onAction: widget.onSuccessAction,
            onClose:
                widget.onCloseSuccess ?? () => Navigator.of(context).pop(true),
          ),
          _PaymentStatus.failure => PaymentFailureCard(
            key: const ValueKey('failure'),
            message: _errorMessage,
            onRetry: _startPayment,
            onChangeMethod: () {
              setState(() {
                _dropOrder();
                _status = _PaymentStatus.selectOption;
                _errorMessage = null;
              });
            },
            onClose: () => Navigator.of(context).pop(false),
          ),
        };

        return PopScope(
          canPop: isSelectStep,
          child: Scaffold(
            backgroundColor: Theme.of(context).colorScheme.primary,
            appBar: AppBar(
              title: Text(switch (_status) {
                _PaymentStatus.selectOption => l10n.orderCheckout,
                _PaymentStatus.success => l10n.paymentReceipt,
                _PaymentStatus.loading ||
                _PaymentStatus.failure ||
                _PaymentStatus.pending => l10n.completePaymentTitle,
              }),
              automaticallyImplyLeading: isSelectStep,
              bottom: IcueContextBar(label: widget.contextLabel),
            ),
            body: IcueSheetBody(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 320),
                switchInCurve: Curves.easeOutCubic,
                switchOutCurve: Curves.easeInCubic,
                transitionBuilder: (child, animation) => FadeTransition(
                  opacity: animation,
                  child: SlideTransition(
                    position: Tween<Offset>(
                      begin: const Offset(0, 0.04),
                      end: Offset.zero,
                    ).animate(animation),
                    child: child,
                  ),
                ),
                child: body,
              ),
            ),
          ),
        );
      },
    );
  }
}
