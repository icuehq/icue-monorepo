import 'package:flutter/foundation.dart';

/// A branch's name and logo, from `/v1.0/getBranchLogoInfo`.
@immutable
class BranchLogo {
  const BranchLogo({required this.id, required this.name, this.bytes});

  factory BranchLogo.fromJson(Map<String, dynamic> json) => BranchLogo(
    id: json['Id'] as int? ?? 0,
    name: json['Name'] as String? ?? '',
    // The logo arrives as a `data:image/...;base64,` URI.
    bytes: Uri.tryParse(json['Logo'] as String? ?? '')?.data?.contentAsBytes(),
  );

  final int id;
  final String name;

  /// The image file; null when the branch has no logo.
  final Uint8List? bytes;
}
