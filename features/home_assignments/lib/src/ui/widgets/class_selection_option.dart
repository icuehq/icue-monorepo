import 'package:auth/auth.dart';

class ClassSelectionOption {
  ClassSelectionOption({
    required this.classId,
    required this.standard,
    required this.sections,
    this.subjectInfo,
  });

  final int classId;
  final List<String> sections;
  final String standard;
  final List<SubjectInfo>? subjectInfo;
}
