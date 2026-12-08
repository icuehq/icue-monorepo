import 'dart:async';

import 'package:api_client/api_client.dart';
import 'package:auth/auth.dart';
import 'package:confetti/confetti.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_cashfree_pg_sdk/api/cferrorresponse/cferrorresponse.dart';
import 'package:flutter_cashfree_pg_sdk/api/cfpayment/cfwebcheckoutpayment.dart';
import 'package:flutter_cashfree_pg_sdk/api/cfpaymentgateway/cfpaymentgatewayservice.dart';
import 'package:flutter_cashfree_pg_sdk/api/cfsession/cfsession.dart';
import 'package:flutter_cashfree_pg_sdk/utils/cfenums.dart';
import 'package:flutter_cashfree_pg_sdk/utils/cfexceptions.dart';
import 'package:go_router/go_router.dart';
import 'package:icue_firebase/icue_firebase.dart';
import 'package:icue_ui/icue_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mess_meals/src/models/meal_order.dart';
import 'package:mess_meals/src/models/payment_outcome.dart';
import 'package:mess_meals/src/models/voucher_purchase.dart';
import 'package:mess_meals/src/models/wallet.dart';
import 'package:mess_meals/src/providers/meals_provider.dart';
import 'package:mess_meals/src/ui/routing/mess_meals_router.dart';
import 'package:mess_meals/src/ui/widgets/checkout_step_view.dart';
import 'package:mess_meals/src/ui/widgets/earlier_payment_dialog.dart';
import 'package:mess_meals/src/ui/widgets/payment_method_selector.dart';
import 'package:mess_meals/src/ui/widgets/payment_pending_card.dart';
import 'package:mess_meals/src/ui/widgets/payment_result_cards.dart';
import 'package:mess_meals/src/ui/widgets/payment_status_switcher.dart';
import 'package:parent_l10n/parent_l10n.dart';
import 'package:provider/provider.dart';

enum _PaymentStatus { selectOption, loading, success, failure, pending }

/// 2-step checkout of meal vouchers or a wallet top-up: select payment method, launch Cashfree, verify
/// status on the server, and show the receipt, pending state or recovery
/// options. The server decides the outcome, never the gateway callback.
class MealPaymentPage extends StatefulWidget {
  const MealPaymentPage({this.selection, this.session, this.topUp, super.key})
    : assert(selection != null || session != null || topUp != null);

  final MealSelection? selection;
  final PaymentSession? session;
  final WalletTopUp? topUp;

  @override
  State<MealPaymentPage> createState() => _MealPaymentPageState();
}

class _MealPaymentPageState extends State<MealPaymentPage> {
  /// Waits between status checks after the gateway reported success.
  static const _settleDelays = [
    Duration(seconds: 2),
    Duration(seconds: 3),
    Duration(seconds: 5),
  ];

  final _gateway = CFPaymentGatewayService();
  // Held so a payment can still be verified after this page is gone.
  late final MealsProvider _meals;
  late final ConfettiController _confetti = ConfettiController(
    duration: const Duration(seconds: 2),
  );

  _PaymentStatus _status = _PaymentStatus.selectOption;
  PaymentOption _selectedOption = PaymentOption.upi;
  String? _activeOrderId;
  String? _activeSessionId;
  ParentStudent? _orderStudent;
  bool _starting = false;
  bool _awaitingGateway = false;
  bool _gatewaySucceeded = false;
  String? _displayOrderId;
  String? _errorMessage;
  String? _loadingMessage;
  DateTime? _paymentSuccessTimestamp;
  MealOrder? _order;
  num _baseAmount = 0;

  bool get _wallet => widget.topUp != null;

  @override
  void initState() {
    super.initState();
    _meals = context.read<MealsProvider>();
    _gateway.setCallback(_onSuccess, _onError);
    _activeOrderId = widget.session?.orderId;
    _activeSessionId = widget.session?.sessionId;

    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final meals = context.read<MealsProvider>();
      final selection = widget.selection;
      if (selection != null) {
        final vouchers = meals.config?.messConfig.vouchers ?? [];
        setState(() {
          _order = meals.buildOrder(selection);
          _baseAmount = selection.totalFor(vouchers);
        });
      }
      final topUp = widget.topUp;
      if (topUp != null) {
        setState(() => _baseAmount = topUp.total);
        // Fees are never reused here: the same total can be for new students.
        meals.calculateCharges(_baseAmount, wallet: true);
      } else if (_baseAmount > 0 && meals.chargesFor(_baseAmount) == null) {
        meals.calculateCharges(_baseAmount);
      }
    });
  }

  @override
  void dispose() {
    _confetti.dispose();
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

  Future<void> _onSuccess(String orderId) async {
    CrashlyticsService.instance.log('meal_payment: success order=$orderId');
    _gatewaySucceeded = true;
    await _resolve(orderId);
  }

  Future<void> _onError(CFErrorResponse error, String orderId) async {
    CrashlyticsService.instance.log(
      'meal_payment: error order=$orderId code=${error.getCode()} ${error.getMessage()}',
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
    final student = _orderStudent ?? _meals.student;
    if (student == null) return;
    if (mounted) {
      if (_status == _PaymentStatus.success) return;
      setState(() {
        _status = _PaymentStatus.loading;
        _awaitingGateway = false;
        _loadingMessage = ParentLocalizations.of(context).verifyingPayment;
        _displayOrderId = orderId;
      });
    }

    // Runs even when the page is gone, so the server hears about the payment.
    final outcome = await _meals.verifyOrder(
      orderId,
      student,
      retryAfter: _gatewaySucceeded ? _settleDelays : const <Duration>[],
      wallet: _wallet,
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
    _confetti.play();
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
    final student = _meals.student;
    if (student == null) return;
    setState(() {
      _status = _PaymentStatus.loading;
      _awaitingGateway = false;
      _loadingMessage = l10n.connectingToGateway;
      _errorMessage = null;
    });

    // Retrying: the order may have been paid or have died since.
    final retried = _activeOrderId;
    if (retried != null && _activeSessionId != null) {
      final outcome = await _meals.verifyOrder(
        retried,
        _orderStudent ?? student,
        wallet: _wallet,
      );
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
      final selection = widget.selection;
      final topUp = widget.topUp;
      if ((selection == null && topUp == null) || _baseAmount <= 0) {
        _showFailure(l10n.missingOrderDetails);
        return;
      }
      if (!await _mayStartNewOrder()) return;
      if (!mounted) return;
      final session = topUp != null
          ? await _meals.walletTopUp(
              topUp,
              paymentMethodsFilters: _selectedOption.paymentMethodsFilters,
              paymentMethod: _selectedOption.code,
            )
          : await _meals.checkOut(
              selection!,
              _baseAmount,
              paymentMethodsFilters: _selectedOption.paymentMethodsFilters,
              selectedCharge: _meals
                  .chargesFor(_baseAmount)
                  ?.chargeForMethod(_selectedOption.code),
              paymentMethod: _selectedOption.code,
            );
      if (!mounted) return;
      if (session == null) {
        _showFailure(l10n.unableToCreateOrder);
        return;
      }
      _activeOrderId = session.orderId;
      _activeSessionId = session.sessionId;
    }
    _orderStudent = student;
    _launchGateway(_activeOrderId!, _activeSessionId!);
  }

  /// Guards against paying twice when an earlier order is not known to be
  /// dead. False when this payment must not go on.
  Future<bool> _mayStartNewOrder() async {
    final earlier = await _meals.unsettledOrder(wallet: _wallet);
    if (!mounted) return false;
    if (earlier == null || earlier.outcome == PaymentOutcome.failed) {
      return true;
    }
    if (earlier.outcome == PaymentOutcome.pending) {
      setState(() {
        _status = _PaymentStatus.pending;
        _activeOrderId = earlier.orderId;
        _activeSessionId = null;
        _displayOrderId = earlier.orderId;
      });
      return false;
    }
    final confirmed = await confirmNewPayment(
      context,
      orderId: earlier.orderId,
      wasPaid: earlier.outcome == PaymentOutcome.paid,
      wallet: _wallet,
    );
    if (!confirmed && mounted) {
      setState(() => _status = _PaymentStatus.selectOption);
    }
    return confirmed;
  }

  void _launchGateway(String orderId, String sessionId) {
    final l10n = ParentLocalizations.of(context);
    _gatewaySucceeded = false;
    try {
      final isProd = ApiEnvironment.fromEnvironment().isProd;
      final session = CFSessionBuilder()
          .setEnvironment(
            isProd ? CFEnvironment.PRODUCTION : CFEnvironment.SANDBOX,
          )
          .setOrderId(orderId)
          .setPaymentSessionId(sessionId)
          .build();
      final cfPayment = CFWebCheckoutPaymentBuilder()
          .setSession(session)
          .build();
      CrashlyticsService.instance.log('meal_payment: start order=$orderId');
      // The SDK can fail without calling back; this offers a way out.
      setState(() => _awaitingGateway = true);
      _gateway.doPayment(cfPayment);
    } on CFException catch (e, stack) {
      unawaited(
        CrashlyticsService.instance.recordError(
          e,
          stack,
          reason: 'meal_payment.cfException',
        ),
      );
      _abandonOrder(e.message);
    } on Object catch (e, stack) {
      unawaited(
        CrashlyticsService.instance.recordError(
          e,
          stack,
          reason: 'meal_payment.doPayment',
        ),
      );
      _abandonOrder(l10n.paymentCouldNotStart);
    }
  }

  /// The gateway never opened, so nothing can have been paid on this order.
  void _abandonOrder(String message) {
    final student = _orderStudent;
    if (student != null) {
      unawaited(_meals.forgetOrder(student, wallet: _wallet));
    }
    _activeOrderId = null;
    _activeSessionId = null;
    _showFailure(message);
  }

  /// Leaving an order behind is safe: the provider remembers it and warns
  /// before another one is created.
  void _dropOrder() {
    if (widget.session != null) return;
    _activeOrderId = null;
    _activeSessionId = null;
  }

  num _effectiveAmount(MealsProvider meals) {
    final charges = meals.chargesFor(_baseAmount, wallet: _wallet);
    final selectedCharge = charges?.chargeForMethod(_selectedOption.code);
    return selectedCharge?.total ?? charges?.total ?? _baseAmount;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = ParentLocalizations.of(context);
    final meals = context.watch<MealsProvider>();
    final student = context.watch<ParentAuthProvider>().selectedStudent;
    final isSelectStep = _status == _PaymentStatus.selectOption;

    final body = switch (_status) {
      _PaymentStatus.selectOption => CheckoutStepView(
        key: const ValueKey('select'),
        baseAmount: _baseAmount,
        order: _order,
        selectedVouchers: widget.selection?.datesByVoucher,
        selectedOption: _selectedOption,
        topUp: widget.topUp,
        charges: meals.chargesFor(_baseAmount, wallet: _wallet),
        chargesReady: meals.chargesReady(_baseAmount, wallet: _wallet),
        chargesFailed: meals.chargesFailed,
        onRetryCharges: () =>
            meals.calculateCharges(_baseAmount, wallet: _wallet),
        student: student,
        onSelectOption: (option) {
          HapticFeedback.selectionClick();
          setState(() {
            _selectedOption = option;
            _dropOrder();
          });
        },
        onProceed: _startPayment,
      ),
      _PaymentStatus.loading => Column(
        key: const ValueKey('loading'),
        children: [
          Expanded(child: PaymentLoadingCard(message: _loadingMessage)),
          if (_awaitingGateway)
            Padding(
              padding: const EdgeInsets.all(16),
              child: TextButton(
                onPressed: () => _resolve(_activeOrderId!),
                child: Text(l10n.checkPaymentStatus),
              ),
            ),
        ],
      ),
      _PaymentStatus.pending => PaymentPendingCard(
        key: const ValueKey('pending'),
        orderId: _displayOrderId,
        onCheckStatus: () => _resolve(_displayOrderId!),
        onViewHistory: _wallet
            ? null
            : () => context.go(MessMealsRoutes.historyPath),
        onClose: () => context.pop(false),
      ),
      _PaymentStatus.success => Stack(
        key: const ValueKey('success'),
        alignment: Alignment.topCenter,
        children: [
          PaymentSuccessCard(
            orderId: _displayOrderId,
            amount: _effectiveAmount(meals),
            paymentOption: _selectedOption,
            timestamp: _paymentSuccessTimestamp ?? DateTime.now(),
            // A top-up can cover several children, so none is named.
            student: _wallet ? null : student,
            message: _wallet ? l10n.walletRecharged : null,
            onViewVouchers: _wallet
                ? null
                : () => context.go(MessMealsRoutes.hubPath),
            onClose: () => context.go('/'),
          ),
          ConfettiWidget(
            confettiController: _confetti,
            blastDirectionality: BlastDirectionality.explosive,
            numberOfParticles: 35,
            gravity: 0.15,
          ),
        ],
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
        onClose: () => context.pop(false),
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
          bottom: IcueContextBar(label: student?.name),
        ),
        body: IcueSheetBody(child: PaymentStatusSwitcher(child: body)),
      ),
    );
  }
}
