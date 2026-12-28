import 'package:mess_meals/src/models/meal_order.dart';

/// Price breakdown, method charges, and gateway sessions now live in `icue_payments`.
class VoucherPurchase {
  const VoucherPurchase({
    required this.id,
    required this.personName,
    required this.status,
    required this.amount,
    required this.convenienceFee,
    required this.paymentMode,
    required this.paymentDate,
    required this.paymentTime,
    required this.lines,
  });

  factory VoucherPurchase.fromJson(Map<String, dynamic> json) =>
      VoucherPurchase(
        id: (json['Id'] as num?)?.toInt() ?? 0,
        personName: json['PersonName'] as String? ?? '',
        status: json['PaymentStatus'] as String? ?? '',
        amount: json['Amount'] as num? ?? 0,
        convenienceFee: json['ConvenienceFee'] as num? ?? 0,
        paymentMode: json['PaymentMode'] as String? ?? '',
        paymentDate: json['PaymentDate'] as String? ?? '',
        paymentTime: json['PaymentTime'] as String? ?? '',
        lines: (json['DaysEligible'] as List<dynamic>? ?? <dynamic>[])
            .map((e) => DaysEligible.fromJson(e as Map<String, dynamic>))
            .toList(),
      );

  final int id;
  final String personName;

  /// `Completed`, `Failed` or `Initiated`.
  final String status;
  final num amount;
  final num convenienceFee;
  final String paymentMode;
  final String paymentDate;
  final String paymentTime;
  final List<DaysEligible> lines;

  bool get isCompleted => status == 'Completed';
}

/// One day of a purchased voucher (`/v2.0/getMealVoucherDetails`).
class VoucherDay {
  const VoucherDay({
    required this.type,
    required this.isUsed,
    required this.isExpired,
    this.displayDate,
    this.expiryDate,
  });

  factory VoucherDay.fromJson(Map<String, dynamic> json) => VoucherDay(
    type: json['Type'] as String? ?? '',
    isUsed: json['IsUsed'] as bool? ?? false,
    isExpired: json['IsExpired'] as bool? ?? false,
    displayDate: json['DisplayDate'] as String?,
    expiryDate: json['ExpiryDate'] as String?,
  );

  final String type;
  final bool isUsed;
  final bool isExpired;
  final String? displayDate;
  final String? expiryDate;
}
