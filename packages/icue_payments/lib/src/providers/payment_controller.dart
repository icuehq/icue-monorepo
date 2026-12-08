import 'package:api_client/api_client.dart';
import 'package:flutter/foundation.dart';
import 'package:icue_payments/src/models/payment_charges.dart';
import 'package:icue_payments/src/models/payment_checkout.dart';
import 'package:icue_payments/src/models/payment_option.dart';
import 'package:icue_payments/src/models/payment_outcome.dart';
import 'package:icue_payments/src/services/pending_order_store.dart';

/// Per-page controller for fee loading, order creation, and server verification.
class PaymentController extends ChangeNotifier {
  PaymentController(this.checkout, this._pendingOrders);

  final PaymentCheckout checkout;
  final PendingOrderStore _pendingOrders;

  PaymentCharges? charges;
  bool loading = false;
  bool chargesFailed = false;
  int _chargesRequest = 0;
  bool _disposed = false;

  /// The price breakdown, only if it is for the checkout's current amount.
  PaymentCharges? get currentCharges =>
      charges?.amount == checkout.amount ? charges : null;

  /// Whether the payable total is known, so paying can be enabled.
  bool get chargesReady {
    if (checkout.amount <= 0) return false;
    return !checkout.hasFees || currentCharges != null;
  }

  /// Asks the server for the price breakdown; skipped when [PaymentCheckout.hasFees]
  /// is false. Only the latest request counts.
  Future<void> loadCharges() async {
    final request = ++_chargesRequest;
    chargesFailed = false;
    if (checkout.amount <= 0 || !checkout.hasFees) {
      charges = null;
      loading = false;
      _notify();
      return;
    }
    if (currentCharges == null) charges = null;
    loading = true;
    _notify();
    final result = await checkout.fetchCharges();
    if (request != _chargesRequest) return;
    charges = result;
    chargesFailed = currentCharges == null;
    loading = false;
    _notify();
  }

  /// Creates the order and remembers it until settled; null when the server
  /// refuses or the payable total is not known yet.
  Future<PaymentSession?> createOrder(PaymentOption option) async {
    if (!chargesReady) return null;
    loading = true;
    _notify();
    final session = await checkout.createOrder(option, currentCharges);
    if (session != null) {
      await _pendingOrders.save(checkout.orderKey, session.orderId);
    }
    loading = false;
    _notify();
    return session;
  }

  /// Asks the server where [orderId] stands, asking again after each of
  /// [retryAfter] while it is unsettled. A settled order is forgotten.
  /// Safe to let run after [dispose].
  Future<PaymentOutcome> verifyOrder(
    String orderId, {
    List<Duration> retryAfter = const <Duration>[],
  }) async {
    var outcome = await _orderOutcome(orderId);
    for (final delay in retryAfter) {
      if (_isSettled(outcome)) break;
      await Future<void>.delayed(delay);
      outcome = await _orderOutcome(orderId);
    }
    if (_isSettled(outcome) &&
        await _pendingOrders.read(checkout.orderKey) == orderId) {
      await _pendingOrders.clear(checkout.orderKey);
    }
    return outcome;
  }

  /// The remembered order for [PaymentCheckout.orderKey], freshly verified; null if none.
  Future<({String orderId, PaymentOutcome outcome})?> unsettledOrder() async {
    final orderId = await _pendingOrders.read(checkout.orderKey);
    if (orderId == null) return null;
    return (orderId: orderId, outcome: await verifyOrder(orderId));
  }

  /// Drops the remembered order: its gateway never opened.
  Future<void> forgetOrder() => _pendingOrders.clear(checkout.orderKey);

  static bool _isSettled(PaymentOutcome outcome) =>
      outcome == PaymentOutcome.paid || outcome == PaymentOutcome.failed;

  Future<PaymentOutcome> _orderOutcome(String orderId) async {
    try {
      return PaymentOutcome.fromStatus(await checkout.orderStatus(orderId));
    } on ApiException {
      return PaymentOutcome.pending; // ApiClient showed the message.
    }
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
