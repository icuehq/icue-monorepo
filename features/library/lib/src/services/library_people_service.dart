import 'package:injectable/injectable.dart';
import 'package:routes/routes.dart';
import 'package:school_library/src/models/library_person.dart';

/// Finds borrowers in the ERP (Node); the Library keeps no list of its own.
@lazySingleton
class LibraryPeopleService {
  LibraryPeopleService(this._routes);

  final RouteService _routes;

  /// The student or staff member (both are ERP records) by admission/staff number or RFID, or null.
  Future<LibraryPerson?> findByIdentifier(
    String memberType,
    String identifier,
  ) async {
    final found = await _routes.findStudentByAdmissionNumberOrRfid(
      identifier.trim().toUpperCase(),
    );
    if (found == null) return null;
    return personFrom(found, memberType: memberType);
  }

  Future<List<Standards>>? _classes;

  /// Classes with their sections, fetched from Node once per session; callers
  /// that ask while it is loading share the same request. A failure is not cached.
  Future<List<Standards>> classes() =>
      _classes ??= _routes.getStandards().onError<Object>((error, stack) {
        _classes = null;
        Error.throwWithStackTrace(error, stack);
      });

  /// Forgets cached ERP data; call when the signed-in user or branch changes.
  void clearCache() => _classes = null;

  /// The students of [classId] in [section] (the whole class when null). Node's endpoint has no paging.
  Future<List<StudentData>> studentsOf(int classId, String? section) async =>
      (await _routes.getStudentsBasic(
        classId: classId,
        section: section,
      )).students;

  LibraryPerson personFrom(
    StudentData student, {
    String memberType = 'STUDENT',
  }) => LibraryPerson(
    memberType: memberType,
    personErpId: student.id,
    name: student.name,
    // Staff belong to no class.
    classId: memberType == 'EMPLOYEE' || student.classId == 0
        ? null
        : student.classId,
    section: memberType == 'EMPLOYEE' ? '' : student.section,
    admissionNumber: student.admissionNumber,
    photoUrl: student.photoUrl,
    detail: [
      if (student.standard.isNotEmpty)
        '${student.standard.toLowerCase().startsWith('class') ? '' : 'Class '}${student.standard}${student.section.isEmpty ? '' : ' (${student.section})'}',
      if (student.admissionNumber.isNotEmpty)
        '${memberType == 'EMPLOYEE' ? 'Staff enrollment ID' : 'Adm.'} ${student.admissionNumber}',
    ].join(' · '),
  );
}
