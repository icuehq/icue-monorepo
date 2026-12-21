import 'dart:io';

import 'package:api_client/api_client.dart';
import 'package:auth/auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:local_storage/local_storage.dart';

class _FakeApiClient extends Fake implements ApiClient {
  @override
  T parse<T>(Response<dynamic> response, T Function(dynamic data) fromJson) =>
      fromJson(response.data);

  int status = 200;
  dynamic body;
  String? lastPath;
  dynamic lastData;
  Options? lastOptions;

  @override
  Future<Response<T>> post<T>(
    String path, {
    dynamic data,
    Map<String, dynamic>? headers,
    Map<String, dynamic>? queryParameters,
    Options? options,
    CancelToken? cancelToken,
  }) async {
    lastPath = path;
    lastData = data;
    lastOptions = options;
    return Response<T>(
      data: body as T,
      statusCode: status,
      requestOptions: RequestOptions(path: path),
    );
  }
}

class _FakeDeviceInfo extends Fake implements ParentDeviceInfo {
  @override
  Map<String, dynamic> get json => <String, dynamic>{'osname': 'Android'};
}

Map<String, dynamic> _studentJson({bool showClassSection = true}) =>
    <String, dynamic>{
      'OrganizationId': 1,
      'BranchId': 2,
      'ZoneId': 3,
      'Id': 10,
      'Name': 'Asha',
      'AdmissionNumber': 'A-1',
      'ClassId': 5,
      'Standard': '6',
      'Section': 'B',
      'Gender': 'F',
      'Roles': <dynamic>[
        <String, dynamic>{'Id': 1, 'Name': 'Parent'},
      ],
      'ParentAppFeature': <String, dynamic>{'Id': 2, 'Name': 'Full'},
      'PickCoordinates': <dynamic>[12, 77.5],
      'ShowClsSec': showClassSection,
    };

void main() {
  group('ParentUser', () {
    test('parses students and survives a toJson round trip', () {
      final user = ParentUser.fromJson(<String, dynamic>{
        'Id': 7,
        'Token': 't',
        'Students': <dynamic>[_studentJson()],
      });
      expect(user.token, 't');
      final student = user.students.single;
      expect(student.name, 'Asha');
      expect(student.pickCoordinates, <double>[12, 77.5]);
      expect(student.classSection, '6 - B');

      final again = ParentStudent.fromJson(student.toJson());
      expect(again.toJson(), student.toJson());
    });

    test('classSection is null when the school hides it', () {
      final student = ParentStudent.fromJson(
        _studentJson(showClassSection: false),
      );
      expect(student.classSection, isNull);
    });

    test('parses numeric and string booleans on student flags', () {
      final json = _studentJson()
        ..['IsServerLessCnfg'] = 1
        ..['ShowETA'] = 'true'
        ..['ShowRoutePanel'] = '0';
      final student = ParentStudent.fromJson(json);
      expect(student.isServerLessConfig, isTrue);
      expect(student.showEta, isTrue);
      expect(student.showRoutePanel, isFalse);
    });
  });

  group('ParentAuthService', () {
    late _FakeApiClient api;
    late ParentAuthService service;

    setUp(() {
      api = _FakeApiClient();
      service = ParentAuthService(api, _FakeDeviceInfo());
    });

    test('generateOtp maps 204 to notRegistered', () async {
      api
        ..status = 204
        ..body = null;
      final outcome = await service.generateOtp('9876543210');
      expect(outcome.result, ParentOtpResult.notRegistered);
      expect(api.lastPath, '/v1.0/generateOtp');
    });

    test('generateOtp returns the server message on 200', () async {
      api.body = <String, dynamic>{'message': 'OTP sent'};
      final outcome = await service.generateOtp('9876543210');
      expect(outcome.result, ParentOtpResult.sent);
      expect(outcome.message, 'OTP sent');
      expect(api.lastOptions?.extra?['no_auth'], isTrue);
    });

    test('login posts username, otp and device info', () async {
      api.body = <String, dynamic>{
        'Id': 7,
        'Token': 't',
        'Students': <dynamic>[],
      };
      final user = await service.login('9876543210', '1234');
      expect(user.id, 7);
      expect(api.lastPath, '/v1.0/parentLogin');
      expect(api.lastData, <String, dynamic>{
        'username': '9876543210',
        'password': '1234',
        'osname': 'Android',
      });
    });
  });

  group('LegacyParentSessionMigrator real Hive', () {
    late Directory tempDir;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('parent_legacy_mig_');
      Hive.init(tempDir.path);
    });

    tearDown(() async {
      await Hive.close();
      Hive.resetAdapters();
      if (tempDir.existsSync()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('migrates legacy token, mobile, studentsList and selected student into parentSession-v1', () async {
      // Seed legacy boxes with exact binary layout from icue-parent.
      Hive
        ..registerAdapter(_LegacyFeatureWriterAdapter(), override: true)
        ..registerAdapter(_LegacyStudentWriterAdapter(), override: true);

      final tokenBox = await Hive.openBox<String>('token');
      await tokenBox.put('token', 'legacy-jwt-999');
      await tokenBox.close();

      final mobileBox = await Hive.openBox<String>('mobile');
      await mobileBox.put('mobile', '9876543210');
      await mobileBox.close();

      // Null rollNo/standard/section/parentName verify null legacy fields do not break migration.
      const student1 = _LegacyStudentRecord(
        id: 101,
        name: 'Asha',
        admissionNumber: 'ADM-1',
      );
      const student2 = _LegacyStudentRecord(
        id: 102,
        name: 'Vikram',
        admissionNumber: 'ADM-2',
        rollNo: '12',
        standard: '7',
        section: 'A',
        parentName: 'Ravi',
      );

      final listBox = await Hive.openBox<dynamic>('studentsList');
      await listBox.addAll([student1, student2]);
      await listBox.close();

      final selectedBox = await Hive.openBox<dynamic>('student');
      await selectedBox.put('selected', student2);
      await selectedBox.close();

      // Simulate restart into the new app with a clean adapter registry.
      await Hive.close();
      Hive.resetAdapters();
      Hive.init(tempDir.path);

      final storageService = StorageService();
      final sessionStorage = ParentSessionStorage(storageService);
      await sessionStorage.init();

      final auth = ParentAuthProvider(
        ParentAuthService(_FakeApiClient(), _FakeDeviceInfo()),
        sessionStorage,
      )..restore();

      expect(auth.isSignedIn, isTrue);
      expect(sessionStorage.token, 'legacy-jwt-999');
      expect(auth.mobile, '9876543210');
      expect(auth.students.map((s) => s.id).toList(), [101, 102]);
      expect(auth.selectedStudent?.id, 102);
      expect(auth.selectedStudent?.name, 'Vikram');
      expect(auth.selectedStudent?.classSection, '7 - A');

      // Legacy boxes must be removed after successful migration.
      expect(await Hive.boxExists('token'), isFalse);
      expect(await Hive.boxExists('mobile'), isFalse);
      expect(await Hive.boxExists('studentsList'), isFalse);
      expect(await Hive.boxExists('student'), isFalse);
    });

    test(
      'preserves token and mobile even when legacy student box is corrupt',
      () async {
        final tokenBox = await Hive.openBox<String>('token');
        await tokenBox.put('token', 'legacy-jwt-fallback');
        await tokenBox.close();

        final mobileBox = await Hive.openBox<String>('mobile');
        await mobileBox.put('mobile', '9123456789');
        await mobileBox.close();

        // Write invalid binary data to the legacy student box.
        await File('${tempDir.path}/student.hive').writeAsBytes([1, 2, 3, 4]);

        final storageService = StorageService();
        final sessionStorage = ParentSessionStorage(storageService);
        await sessionStorage.init();

        final auth = ParentAuthProvider(
          ParentAuthService(_FakeApiClient(), _FakeDeviceInfo()),
          sessionStorage,
        )..restore();

        expect(auth.isSignedIn, isTrue);
        expect(sessionStorage.token, 'legacy-jwt-fallback');
        expect(auth.mobile, '9123456789');
        expect(auth.students, isEmpty);
        expect(auth.selectedStudent, isNull);
      },
    );

    test('does not overwrite an existing parentSession-v1 session', () async {
      final storageService = StorageService();
      final sessionStorage = ParentSessionStorage(storageService);
      await sessionStorage.init();
      await sessionStorage.saveSession(token: 'new-jwt', mobile: '9999999999');

      final legacyTokenBox = await Hive.openBox<String>('token');
      await legacyTokenBox.put('token', 'old-jwt');
      await legacyTokenBox.close();

      final migrated = await LegacyParentSessionMigrator.migrateIfNeeded(
        sessionStorage,
      );
      expect(migrated, isFalse);
      expect(sessionStorage.token, 'new-jwt');
      expect(sessionStorage.mobile, '9999999999');
    });

    test('does nothing on fresh install with no legacy boxes', () async {
      final storageService = StorageService();
      final sessionStorage = ParentSessionStorage(storageService);
      await sessionStorage.init();

      expect(sessionStorage.token, isNull);
      expect(sessionStorage.students, isEmpty);
      expect(sessionStorage.selected, isNull);
    });
  });
}

class _LegacyStudentRecord {
  const _LegacyStudentRecord({
    required this.id,
    required this.name,
    required this.admissionNumber,
    this.rollNo,
    this.standard,
    this.section,
    this.parentName,
  });

  final int id;
  final String name;
  final String admissionNumber;
  final String? rollNo;
  final String? standard;
  final String? section;
  final String? parentName;
}

class _LegacyFeatureWriterAdapter extends TypeAdapter<ParentAppFeature> {
  @override
  final int typeId = 3;

  @override
  ParentAppFeature read(BinaryReader reader) =>
      throw UnsupportedError('Write-only test adapter');

  @override
  void write(BinaryWriter writer, ParentAppFeature obj) {
    writer
      ..writeByte(2)
      ..writeByte(0)
      ..write(obj.id)
      ..writeByte(1)
      ..write(obj.name);
  }
}

class _LegacyStudentWriterAdapter extends TypeAdapter<_LegacyStudentRecord> {
  @override
  final int typeId = 2;

  @override
  _LegacyStudentRecord read(BinaryReader reader) =>
      throw UnsupportedError('Write-only test adapter');

  @override
  void write(BinaryWriter writer, _LegacyStudentRecord obj) {
    writer
      ..writeByte(40)
      ..writeByte(0)
      ..write(obj.admissionNumber)
      ..writeByte(1)
      ..write(null)
      ..writeByte(2)
      ..write(2)
      ..writeByte(3)
      ..write(5)
      ..writeByte(4)
      ..write(null)
      ..writeByte(5)
      ..write(<double>[])
      ..writeByte(6)
      ..write(null)
      ..writeByte(7)
      ..write(null)
      ..writeByte(8)
      ..write('F')
      ..writeByte(9)
      ..write(obj.id)
      ..writeByte(10)
      ..write(false)
      ..writeByte(11)
      ..write(false)
      ..writeByte(12)
      ..write(false)
      ..writeByte(13)
      ..write(true)
      ..writeByte(14)
      ..write(true)
      ..writeByte(15)
      ..write(null)
      ..writeByte(16)
      ..write(obj.name)
      ..writeByte(17)
      ..write(1)
      ..writeByte(18)
      ..write(const ParentAppFeature(id: 2, name: 'Full'))
      ..writeByte(19)
      ..write(obj.parentName)
      ..writeByte(20)
      ..write(null)
      ..writeByte(21)
      ..write(<double>[12.0, 77.5])
      ..writeByte(22)
      ..write(null)
      ..writeByte(23)
      ..write(9876543210)
      ..writeByte(24)
      ..write(const <ParentAppFeature>[ParentAppFeature(id: 1, name: 'Parent')])
      ..writeByte(25)
      ..write(obj.rollNo)
      ..writeByte(26)
      ..write(null)
      ..writeByte(27)
      ..write(obj.section)
      ..writeByte(28)
      ..write(true)
      ..writeByte(29)
      ..write(true)
      ..writeByte(30)
      ..write(true)
      ..writeByte(31)
      ..write(true)
      ..writeByte(32)
      ..write(null)
      ..writeByte(33)
      ..write(obj.standard)
      ..writeByte(34)
      ..write(3)
      ..writeByte(35)
      ..write('Oakridge')
      ..writeByte(36)
      ..write(<double>[])
      ..writeByte(37)
      ..write(obj.standard != null && obj.section != null)
      ..writeByte(38)
      ..write(true)
      ..writeByte(39)
      ..write(false);
  }
}
