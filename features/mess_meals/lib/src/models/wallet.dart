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
