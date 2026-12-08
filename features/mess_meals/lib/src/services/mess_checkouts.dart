import 'package:auth/auth.dart';
import 'package:icue_payments/icue_payments.dart';
import 'package:mess_meals/src/models/meal_order.dart';
import 'package:mess_meals/src/models/wallet.dart';
import 'package:mess_meals/src/services/mess_meals_service.dart';

/// Checkout implementation for buying mess meal vouchers.
class MealVoucherCheckout extends PaymentCheckout {
  MealVoucherCheckout(
    this._service,
    this.student, {
    required this.order,
    required this.amount,
    required this.hasFees,
  });

  final MessMealsService _service;
  final ParentStudent student;
  final MealOrder order;

  @override
  final num amount;

  @override
  final bool hasFees;

  @override
  String get orderKey => 'meal-${student.id}';

  @override
  Future<PaymentCharges?> fetchCharges() =>
      _service.calculateCharges(student, amount);

  @override
  Future<PaymentSession?> createOrder(
    PaymentOption option,
    PaymentCharges? charges,
  ) => _service.checkOut(
    student: student,
    order: order,
    amount: amount,
    convenienceFeeEnabled: hasFees,
    charges: charges,
    selectedCharge: charges?.chargeForMethod(option.code),
    paymentMethodsFilters: option.paymentMethodsFilters,
    paymentMethod: option.code,
  );

  @override
  Future<String?> orderStatus(String orderId) =>
      _service.refreshOrderStatus(student, orderId);
}

/// Checkout implementation for a mess wallet top-up.
class WalletTopUpCheckout extends PaymentCheckout {
  WalletTopUpCheckout(this._service, this.student, {required this.topUp});

  final MessMealsService _service;
  final ParentStudent student;
  final WalletTopUp topUp;

  @override
  String get orderKey => 'wallet-${student.id}';

  @override
  num get amount => topUp.total;

  @override
  bool get hasFees => true;

  @override
  Future<PaymentCharges?> fetchCharges() =>
      _service.calculateTopUpCharges(student, topUp.total);

  @override
  Future<PaymentSession?> createOrder(
    PaymentOption option,
    PaymentCharges? charges,
  ) async {
    if (charges == null) return null;
    return _service.walletTopUp(
      student: student,
      topUp: topUp,
      charge: charges.chargeForMethod(option.code) ?? charges.asMethodCharge(),
      paymentMethod: option.code,
      paymentMethodsFilters: option.paymentMethodsFilters,
    );
  }

  @override
  Future<String?> orderStatus(String orderId) =>
      _service.refreshTopUpStatus(student, orderId);
}
