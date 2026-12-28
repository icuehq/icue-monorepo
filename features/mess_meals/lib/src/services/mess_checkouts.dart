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

  /// Where the student's unfinished voucher order is remembered.
  static String orderKeyFor(ParentStudent student) => 'meal-${student.id}';

  @override
  String get orderKey => orderKeyFor(student);

  @override
  Future<PaymentCharges?> fetchCharges() =>
      _service.fetchVoucherCharges(student, amount);

  @override
  Future<PaymentSession?> createOrder(
    PaymentOption option,
    PaymentMethodCharge? charge,
  ) => _service.createVoucherOrder(
    student: student,
    order: order,
    amount: amount,
    convenienceFeeEnabled: hasFees,
    charge: charge,
    paymentMethodsFilters: option.paymentMethodsFilters,
    paymentMethod: option.code,
  );

  @override
  Future<String?> orderStatus(String orderId) =>
      _service.voucherOrderStatus(student, orderId);
}

/// Checkout implementation for a mess wallet top-up.
class WalletTopUpCheckout extends PaymentCheckout {
  WalletTopUpCheckout(this._service, this.student, {required this.topUp});

  final MessMealsService _service;
  final ParentStudent student;
  final WalletTopUp topUp;

  /// Where the student's unfinished top-up order is remembered.
  static String orderKeyFor(ParentStudent student) => 'wallet-${student.id}';

  @override
  String get orderKey => orderKeyFor(student);

  @override
  num get amount => topUp.total;

  @override
  bool get hasFees => true;

  @override
  Future<PaymentCharges?> fetchCharges() =>
      _service.fetchTopUpCharges(student, topUp.total);

  @override
  Future<PaymentSession?> createOrder(
    PaymentOption option,
    PaymentMethodCharge? charge,
  ) async {
    if (charge == null) return null;
    return _service.createTopUpOrder(
      student: student,
      topUp: topUp,
      charge: charge,
      paymentMethod: option.code,
      paymentMethodsFilters: option.paymentMethodsFilters,
    );
  }

  @override
  Future<String?> orderStatus(String orderId) =>
      _service.topUpOrderStatus(student, orderId);
}
