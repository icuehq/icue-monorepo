import 'package:icue_ui/icue_ui.dart';
import 'package:intl/intl.dart';

/// A child of the same parent whose wallet can be topped up (`/v2.0/getSiblings`).
class WalletSibling {
  const WalletSibling({
    required this.id,
    required this.uid,
    required this.name,
    this.standard = '',
    this.section = '',
    this.academicYear = '',
    this.primaryContact,
    this.secondaryContact,
    this.admissionNumber = '',
    this.walletBalance = 0,
  });

  factory WalletSibling.fromJson(Map<String, dynamic> json) => WalletSibling(
    id: (json['Id'] as num).toInt(),
    uid: json['UID'] as String? ?? '',
    name: (json['Name'] as String? ?? '').trim(),
    standard: json['Standard'] as String? ?? '',
    section: json['Section'] as String? ?? '',
    academicYear: json['AcademicYear'] as String? ?? '',
    primaryContact: json['PrimaryContact'] as num?,
    secondaryContact: json['SecondaryContact'] as num?,
    admissionNumber: json['AdmissionNumber'] as String? ?? '',
    walletBalance: json['WalletBalAmt'] as num? ?? 0,
  );

  final int id;
  final String uid;
  final String name;
  final String standard;
  final String section;
  final String academicYear;
  final num? primaryContact;
  final num? secondaryContact;
  final String admissionNumber;
  final num walletBalance;

  String get classSection =>
      [standard, section].where((part) => part.isNotEmpty).join(' - ');

  Map<String, dynamic> toJson() => <String, dynamic>{
    'Id': id,
    'UID': uid,
    'Name': name,
    'Standard': standard,
    'Section': section,
    'AcademicYear': academicYear,
    'PrimaryContact': primaryContact,
    'SecondaryContact': secondaryContact,
    'AdmissionNumber': admissionNumber,
  };
}

/// What the parent wants to add: rupees per sibling.
class WalletTopUp {
  const WalletTopUp(this.amounts);

  final Map<WalletSibling, int> amounts;

  int get total => amounts.values.fold(0, (sum, amount) => sum + amount);
}

/// Payment states a recharge can be filtered by; [label] is what rows carry.
enum RechargeStatus {
  initiated('PYMT_INIT', 'Initiated'),
  completed('PYMT_CPLT', 'Completed'),
  failed('PYMT_FAIL', 'Failed');

  const RechargeStatus(this.code, this.label);
  final String code;
  final String label;
}

/// What the recharge history is narrowed to.
class RechargeFilter {
  const RechargeFilter({required this.period, this.status});

  /// The month [now] falls in.
  factory RechargeFilter.month(DateTime now) => RechargeFilter(
    period: IcueFilterResult.byMonth(
      month: DateFormat('MMMM', 'en_US').format(now),
      year: '${now.year}',
    ),
  );

  final IcueFilterResult period;
  final RechargeStatus? status;

  Map<String, dynamic> toJson() => <String, dynamic>{
    ...switch (period.mode) {
      IcueFilterMode.byDate => <String, dynamic>{
        'ReportMode': 'bydate',
        'FromDate': period.date!.toUsDate(),
      },
      IcueFilterMode.byRange => <String, dynamic>{
        'ReportMode': 'byperiod',
        'FromDate': period.range!.start.toUsDate(),
        'ToDate': period.range!.end.toUsDate(),
      },
      IcueFilterMode.byMonth => <String, dynamic>{
        'ReportMode': 'bymonth',
        'Month': DateFormat('MMMM', 'en_US').parse(period.month!).month,
        'Year': int.parse(period.year!),
      },
    },
    'PaymentStatusCode': ?status?.code,
  };
}

/// One wallet top-up payment (`/v2.0/fetchUserWalletPayments`).
class WalletRecharge {
  const WalletRecharge({
    required this.id,
    required this.paidAt,
    required this.amount,
    required this.subAmount,
    required this.convenienceFee,
    required this.referenceId,
    required this.status,
    required this.students,
  });

  factory WalletRecharge.fromJson(Map<String, dynamic> json) => WalletRecharge(
    id: (json['Id'] as num).toInt(),
    // The server sends India time marked as UTC (`Z`), so the zone is dropped.
    paidAt:
        DateTime.tryParse(
          (json['PaymentDate'] as String? ?? '').replaceFirst('Z', ''),
        ) ??
        DateTime.fromMillisecondsSinceEpoch(0),
    amount: json['Amount'] as num? ?? 0,
    subAmount: json['SubAmount'] as num? ?? 0,
    convenienceFee: json['ConvenienceFee'] as num? ?? 0,
    referenceId: json['ReferenceId'] as String? ?? '',
    status: json['PaymentStatus'] as String? ?? '',
    students: [
      for (final student in json['Students'] as List<dynamic>? ?? <dynamic>[])
        WalletRechargeShare.fromJson(student as Map<String, dynamic>),
    ],
  );

  final int id;
  final DateTime paidAt;

  /// What was paid: [subAmount] plus [convenienceFee].
  final num amount;
  final num subAmount;
  final num convenienceFee;
  final String referenceId;
  final String status;
  final List<WalletRechargeShare> students;
}

/// How much of a recharge went to one child's wallet.
class WalletRechargeShare {
  const WalletRechargeShare({required this.name, required this.amount});

  factory WalletRechargeShare.fromJson(Map<String, dynamic> json) =>
      WalletRechargeShare(
        name: (json['Name'] as String? ?? '').trim(),
        amount: json['Amount'] as num? ?? 0,
      );

  final String name;
  final num amount;
}
