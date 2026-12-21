import 'package:icue_payments/src/models/payment_charges.dart';
import 'package:icue_payments/src/models/payment_option.dart';

/// Contract a feature implements to take an online payment through `PaymentPage`.
abstract class PaymentCheckout {
  /// Where an unfinished order is remembered, e.g. `meal-39460`.
  String get orderKey;

  /// Amount before any convenience fee.
  num get amount;

  /// False when the school charges no fee, so none is looked up.
  bool get hasFees;

  Future<PaymentCharges?> fetchCharges();

  /// [charge] is what [option] costs; null when [hasFees] is false.
  /// Null when the server refuses or sends no order id.
  Future<PaymentSession?> createOrder(
    PaymentOption option,
    PaymentMethodCharge? charge,
  );

  /// The server's raw status of the order.
  Future<String?> orderStatus(String orderId);
}
