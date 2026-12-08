/// Price breakdown the server computes for an order.
class PaymentCharges {
  const PaymentCharges({
    required this.amount,
    required this.convenienceFee,
    required this.showConvenienceFee,
    required this.vendorAmount,
    required this.total,
    this.err,
    this.message,
    this.paymentMethod,
    this.paymentMethods = const <PaymentMethodCharge>[],
  });

  factory PaymentCharges.fromJson(Map<String, dynamic> json) => PaymentCharges(
    err: json['err'] as bool?,
    message: json['message'] as String?,
    amount: json['Amount'] as num? ?? 0,
    convenienceFee: json['ConvFee'] as num? ?? 0,
    showConvenienceFee: json['IsShowConvCharges'] as bool? ?? false,
    vendorAmount: json['VndrAmount'] as num? ?? 0,
    total: json['TotalAmt'] as num? ?? 0,
    paymentMethod: json['PymntMethod'] as String?,
    paymentMethods: (json['PymntMethods'] as List<dynamic>? ?? <dynamic>[])
        .map((e) => PaymentMethodCharge.fromJson(e as Map<String, dynamic>))
        .toList(),
  );

  final bool? err;
  final String? message;
  final num amount;
  final num convenienceFee;
  final bool showConvenienceFee;
  final num vendorAmount;
  final num total;
  final String? paymentMethod;
  final List<PaymentMethodCharge> paymentMethods;

  /// Returns the method-specific fee breakdown matching [methodCode], if any.
  PaymentMethodCharge? chargeForMethod(String methodCode) {
    if (paymentMethods.isEmpty) return null;
    final normalized = methodCode.replaceAll('_', '').toUpperCase();
    for (final method in paymentMethods) {
      if (method.paymentMethod.replaceAll('_', '').toUpperCase() ==
          normalized) {
        return method;
      }
    }
    return null;
  }

  /// Converts the top-level charges into a [PaymentMethodCharge] fallback.
  PaymentMethodCharge asMethodCharge() => PaymentMethodCharge(
    amount: amount,
    showConvenienceFee: showConvenienceFee,
    vendorAmount: vendorAmount,
    convenienceFee: convenienceFee,
    total: total,
    paymentMethod: paymentMethod ?? 'ALL',
  );

  /// Fields of the checkout body; `ConvFee` is sent as `ConvenienceFee`.
  Map<String, dynamic> toCheckoutJson() => <String, dynamic>{
    'Amount': amount,
    'IsShowConvCharges': showConvenienceFee,
    'VndrAmount': vendorAmount,
    'ConvenienceFee': convenienceFee,
    'TotalAmt': total,
  };
}

/// Method-specific convenience fee breakdown inside [PaymentCharges.paymentMethods].
class PaymentMethodCharge {
  const PaymentMethodCharge({
    required this.amount,
    required this.showConvenienceFee,
    required this.vendorAmount,
    required this.convenienceFee,
    required this.total,
    required this.paymentMethod,
  });

  factory PaymentMethodCharge.fromJson(Map<String, dynamic> json) =>
      PaymentMethodCharge(
        amount: json['Amount'] as num? ?? 0,
        showConvenienceFee: json['IsShowConvCharges'] as bool? ?? false,
        vendorAmount: json['VndrAmount'] as num? ?? 0,
        convenienceFee: json['ConvFee'] as num? ?? 0,
        total: json['TotalAmt'] as num? ?? 0,
        paymentMethod: json['PymntMethod'] as String? ?? '',
      );

  final num amount;
  final num convenienceFee;
  final bool showConvenienceFee;
  final num vendorAmount;
  final num total;
  final String paymentMethod;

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

  final String orderId;
  final String sessionId;
}
