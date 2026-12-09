import 'package:icue_payments/src/models/payment_option.dart';

/// Price breakdown the server computes for an order.
class PaymentCharges {
  const PaymentCharges({
    required this.amount,
    required this.convenienceFee,
    required this.showConvenienceFee,
    required this.vendorAmount,
    required this.total,
    this.paymentMethods = const <PaymentMethodCharge>[],
  });

  factory PaymentCharges.fromJson(Map<String, dynamic> json) => PaymentCharges(
    amount: json['Amount'] as num? ?? 0,
    convenienceFee: json['ConvFee'] as num? ?? 0,
    showConvenienceFee: json['IsShowConvCharges'] as bool? ?? false,
    vendorAmount: json['VndrAmount'] as num? ?? 0,
    total: json['TotalAmt'] as num? ?? 0,
    paymentMethods: (json['PymntMethods'] as List<dynamic>? ?? <dynamic>[])
        .map((e) => PaymentMethodCharge.fromJson(e as Map<String, dynamic>))
        .toList(),
  );

  final num amount;
  final num convenienceFee;
  final bool showConvenienceFee;
  final num vendorAmount;
  final num total;
  final List<PaymentMethodCharge> paymentMethods;

  /// What paying with [option] costs: its own breakdown, else the overall one.
  PaymentMethodCharge forOption(PaymentOption option) {
    final code = option.code.replaceAll('_', '').toUpperCase();
    for (final method in paymentMethods) {
      if (method.methodCode.replaceAll('_', '').toUpperCase() == code) {
        return method;
      }
    }
    return PaymentMethodCharge(
      amount: amount,
      showConvenienceFee: showConvenienceFee,
      vendorAmount: vendorAmount,
      convenienceFee: convenienceFee,
      total: total,
      methodCode: option.code,
    );
  }
}

/// Method-specific convenience fee breakdown inside [PaymentCharges.paymentMethods].
class PaymentMethodCharge {
  const PaymentMethodCharge({
    required this.amount,
    required this.showConvenienceFee,
    required this.vendorAmount,
    required this.convenienceFee,
    required this.total,
    required this.methodCode,
  });

  factory PaymentMethodCharge.fromJson(Map<String, dynamic> json) =>
      PaymentMethodCharge(
        amount: json['Amount'] as num? ?? 0,
        showConvenienceFee: json['IsShowConvCharges'] as bool? ?? false,
        vendorAmount: json['VndrAmount'] as num? ?? 0,
        convenienceFee: json['ConvFee'] as num? ?? 0,
        total: json['TotalAmt'] as num? ?? 0,
        methodCode: json['PymntMethod'] as String? ?? '',
      );

  final num amount;
  final num convenienceFee;
  final bool showConvenienceFee;
  final num vendorAmount;
  final num total;
  final String methodCode;

  /// Fields of the checkout body; `ConvFee` is sent as `ConvenienceFee`.
  Map<String, dynamic> toCheckoutJson() => <String, dynamic>{
    'Amount': amount,
    'IsShowConvCharges': showConvenienceFee,
    'VndrAmount': vendorAmount,
    'ConvenienceFee': convenienceFee,
    'TotalAmt': total,
  };
}

/// What the payment gateway needs to open a checkout.
class PaymentSession {
  const PaymentSession({required this.orderId, required this.sessionId});

  /// Null when the server sent no order or session id: without them the
  /// payment could neither start nor be confirmed.
  static PaymentSession? tryParse(Map<String, dynamic>? body) {
    final orderId = body?['OrderId'] ?? body?['order_id'];
    final sessionId = body?['paymentSessionId'];
    if (orderId == null || sessionId == null) return null;
    return PaymentSession(orderId: '$orderId', sessionId: '$sessionId');
  }

  final String orderId;
  final String sessionId;
}
