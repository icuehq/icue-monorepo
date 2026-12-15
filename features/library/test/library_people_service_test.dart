import 'package:flutter_test/flutter_test.dart';
import 'package:routes/routes.dart';
import 'package:school_library/src/services/library_people_service.dart';

class _FakeRouteService extends Fake implements RouteService {
  String? lastSearchValue;
  StudentData? result;

  @override
  Future<StudentData?> findStudentByAdmissionNumberOrRfid(String value) async {
    lastSearchValue = value;
    return result;
  }
}

void main() {
  test(
    'findByIdentifier trims and uppercases identifier before calling server',
    () async {
      final routes = _FakeRouteService()
        ..result = const StudentData(
          id: 42,
          name: 'Aarav',
          admissionNumber: 'ADM123',
        );
      final service = LibraryPeopleService(routes);

      final person = await service.findByIdentifier('STUDENT', '  adm123  ');

      expect(routes.lastSearchValue, 'ADM123');
      expect(person?.admissionNumber, 'ADM123');
      expect(person?.personErpId, 42);
    },
  );
}
