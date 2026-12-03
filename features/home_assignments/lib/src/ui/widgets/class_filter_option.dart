class ClassFilterOption {
  ClassFilterOption({
    required this.classId,
    required this.standard,
    required this.sections,
  });

  final int classId;
  final List<String> sections;
  final String standard;
}
