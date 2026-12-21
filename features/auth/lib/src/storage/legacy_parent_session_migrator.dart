import 'package:api_client/api_client.dart';
import 'package:auth/src/models/parent_user.dart';
import 'package:auth/src/storage/parent_session_storage.dart';
import 'package:hive_ce/hive.dart';

/// One-time migration from the legacy `icue-parent` Hive boxes (`token`,
/// `mobile`, `studentsList`, `student`) into [ParentSessionStorage]
/// (`parentSession-v1`) so existing parents stay signed in across updates.
class LegacyParentSessionMigrator {
  const LegacyParentSessionMigrator._();

  static const _legacyTokenBox = 'token';
  static const _legacyMobileBox = 'mobile';
  static const _legacyStudentsListBox = 'studentsList';
  static const _legacyStudentBox = 'student';
  static const _legacyBoxesToDelete = <String>[
    _legacyTokenBox,
    _legacyMobileBox,
    _legacyStudentsListBox,
    _legacyStudentBox,
    'fcmtoken',
    'driverMobile',
    'routeCoordinates',
    'studentPoint',
    'vehicleDetails',
    'parentVehicles',
  ];

  /// Migrates any legacy session into [sessionStorage]. Returns `true` when a
  /// token was migrated. Never throws so startup cannot be blocked by stale
  /// or corrupt legacy files.
  static Future<bool> migrateIfNeeded(
    ParentSessionStorage sessionStorage,
  ) async {
    if (sessionStorage.token?.isNotEmpty ?? false) return false;

    try {
      if (!await Hive.boxExists(_legacyTokenBox)) return false;

      final token = await _readStringEntry(_legacyTokenBox, 'token');
      if (token == null || token.trim().isEmpty) {
        await _cleanupLegacyBoxes();
        return false;
      }

      final mobile = await _readStringEntry(_legacyMobileBox, 'mobile');
      await sessionStorage.saveSession(token: token, mobile: mobile);

      final (:students, :selected) = await _readLegacyStudents();
      final effectiveStudents = students.isNotEmpty
          ? students
          : <ParentStudent>[?selected];
      if (effectiveStudents.isNotEmpty) {
        await sessionStorage.saveStudents(effectiveStudents);
      }
      if (selected != null) {
        await sessionStorage.saveSelected(selected);
      }

      await _cleanupLegacyBoxes();
      return true;
    } on Object catch (error, stack) {
      reportError(error, stack, 'LegacyParentSessionMigrator.migrateIfNeeded');
      return sessionStorage.token?.isNotEmpty ?? false;
    }
  }

  static Future<String?> _readStringEntry(String boxName, String key) async {
    Box<dynamic>? box;
    try {
      if (!await Hive.boxExists(boxName)) return null;
      box = await Hive.openBox<dynamic>(boxName);
      return box.get(key)?.toString();
    } on Object catch (error, stack) {
      reportError(error, stack, 'LegacyParentSessionMigrator.$boxName');
      return null;
    } finally {
      await _closeBoxSafely(box);
    }
  }

  static Future<({List<ParentStudent> students, ParentStudent? selected})>
  _readLegacyStudents() async {
    _ensureLegacyAdaptersRegistered();
    final students = <ParentStudent>[];
    ParentStudent? selected;

    Box<dynamic>? listBox;
    try {
      if (await Hive.boxExists(_legacyStudentsListBox)) {
        listBox = await Hive.openBox<dynamic>(_legacyStudentsListBox);
        for (final item in listBox.values) {
          if (item is ParentStudent) students.add(item);
        }
      }
    } on Object catch (error, stack) {
      reportError(error, stack, 'LegacyParentSessionMigrator.studentsList');
    } finally {
      await _closeBoxSafely(listBox);
    }

    Box<dynamic>? selectedBox;
    try {
      if (await Hive.boxExists(_legacyStudentBox)) {
        selectedBox = await Hive.openBox<dynamic>(_legacyStudentBox);
        final raw = selectedBox.get('selected');
        if (raw is ParentStudent) selected = raw;
      }
    } on Object catch (error, stack) {
      reportError(error, stack, 'LegacyParentSessionMigrator.student');
    } finally {
      await _closeBoxSafely(selectedBox);
    }

    return (students: students, selected: selected);
  }

  static void _ensureLegacyAdaptersRegistered() {
    if (!Hive.isAdapterRegistered(_LegacyAppFeatureAdapter.id)) {
      Hive.registerAdapter(_LegacyAppFeatureAdapter());
    }
    if (!Hive.isAdapterRegistered(_LegacyStudentAdapter.id)) {
      Hive.registerAdapter(_LegacyStudentAdapter());
    }
  }

  static Future<void> _closeBoxSafely(Box<dynamic>? box) async {
    if (box == null || !box.isOpen) return;
    try {
      await box.close();
    } on Object catch (error, stack) {
      reportError(error, stack, 'LegacyParentSessionMigrator.closeBox');
    }
  }

  static Future<void> _cleanupLegacyBoxes() async {
    for (final boxName in _legacyBoxesToDelete) {
      try {
        if (Hive.isBoxOpen(boxName)) {
          await Hive.box<dynamic>(boxName).close();
        }
        if (await Hive.boxExists(boxName)) {
          await Hive.deleteBoxFromDisk(boxName);
        }
      } on Object catch (error, stack) {
        reportError(
          error,
          stack,
          'LegacyParentSessionMigrator.delete.$boxName',
        );
      }
    }
  }
}

/// Read-only adapter for legacy `ParentAppFeature` (`typeId: 3`).
class _LegacyAppFeatureAdapter extends TypeAdapter<ParentAppFeature> {
  static const int id = 3;

  @override
  final int typeId = id;

  @override
  ParentAppFeature read(BinaryReader reader) {
    final count = reader.readByte();
    final fields = <int, dynamic>{
      for (var i = 0; i < count; i++) reader.readByte(): reader.read(),
    };
    return ParentAppFeature(
      id: (fields[0] as num?)?.toInt() ?? 0,
      name: fields[1]?.toString() ?? '',
    );
  }

  @override
  void write(BinaryWriter writer, ParentAppFeature obj) {
    throw UnsupportedError('Read-only legacy migration adapter');
  }
}

/// Null-safe read-only adapter for legacy `Student` (`typeId: 2`).
class _LegacyStudentAdapter extends TypeAdapter<ParentStudent> {
  static const int id = 2;

  @override
  final int typeId = id;

  @override
  ParentStudent read(BinaryReader reader) {
    final count = reader.readByte();
    final fields = <int, dynamic>{
      for (var i = 0; i < count; i++) reader.readByte(): reader.read(),
    };
    return ParentStudent(
      organizationId: (fields[17] as num).toInt(),
      branchId: (fields[2] as num).toInt(),
      zoneId: (fields[34] as num).toInt(),
      id: (fields[9] as num).toInt(),
      name: fields[16]?.toString() ?? '',
      rollNo: fields[25]?.toString(),
      admissionNumber: fields[0]?.toString() ?? '',
      classId: (fields[3] as num?)?.toInt() ?? 0,
      standard: fields[33]?.toString(),
      section: fields[27]?.toString(),
      gender: fields[8]?.toString() ?? '',
      parentName: fields[19]?.toString(),
      primaryContact: fields[23]?.toString(),
      secondaryContact: fields[26]?.toString(),
      pickPoint: fields[22]?.toString(),
      pickArea: fields[20]?.toString(),
      pickCoordinates: _toDoubles(fields[21]),
      dropArea: fields[4]?.toString(),
      dropPoint: fields[6]?.toString(),
      dropCoordinates: _toDoubles(fields[5]),
      roles: (fields[24] as List<dynamic>? ?? <dynamic>[])
          .whereType<ParentAppFeature>()
          .toList(),
      isMessOpted: _toBool(fields[13]),
      isTransportOpted: _toBool(fields[14]),
      area: fields[1],
      parentAppFeature: fields[18] is ParentAppFeature
          ? fields[18] as ParentAppFeature
          : const ParentAppFeature(id: 0, name: ''),
      showRoutePanel: _toBool(fields[31]),
      showNotification: _toBool(fields[30]),
      showContactNo: _toBool(fields[28]),
      showEta: _toBool(fields[29]),
      etaInfo: fields[7]?.toString(),
      socketServer: fields[32]?.toString(),
      locSocketServer: fields[15]?.toString(),
      isLeavesDisabled: _toBool(fields[12]),
      isHidePayments: _toBool(fields[11]),
      isEscortPhotos: _toBool(fields[10]),
      schoolName: fields[35]?.toString(),
      schoolPoint: _toDoubles(fields[36]),
      showClassSection: _toBool(fields[37]) ?? false,
      enabledParentVehicles: _toBool(fields[38]),
      isServerLessConfig: _toBool(fields[39]),
    );
  }

  static List<double> _toDoubles(dynamic value) => value is List<dynamic>
      ? value.whereType<num>().map((e) => e.toDouble()).toList()
      : <double>[];

  static bool? _toBool(dynamic value) {
    if (value is bool) return value;
    if (value is num) return value == 1;
    if (value is String) {
      final lower = value.toLowerCase();
      return lower == 'true' || lower == '1';
    }
    return null;
  }

  @override
  void write(BinaryWriter writer, ParentStudent obj) {
    throw UnsupportedError('Read-only legacy migration adapter');
  }
}
