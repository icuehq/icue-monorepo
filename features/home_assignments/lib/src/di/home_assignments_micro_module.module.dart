//@GeneratedMicroModule;HomeAssignmentsPackageModule;package:home_assignments/src/di/home_assignments_micro_module.module.dart
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint
// coverage:ignore-file

// ignore_for_file: no_leading_underscores_for_library_prefixes

import 'dart:async' as _i687;

import 'package:api_client/api_client.dart' as _i633;
import 'package:home_assignments/src/providers/home_assignment_provider.dart'
    as _i100;
import 'package:home_assignments/src/services/home_assignment_service.dart'
    as _i163;
import 'package:injectable/injectable.dart' as _i526;

class HomeAssignmentsPackageModule extends _i526.MicroPackageModule {
  // initializes the registration of main-scope dependencies inside of GetIt
  @override
  _i687.FutureOr<void> init(_i526.GetItHelper gh) {
    gh.lazySingleton<_i163.HomeAssignmentService>(
      () => _i163.HomeAssignmentService(gh<_i633.ApiClient>()),
    );
    gh.lazySingleton<_i100.HomeAssignmentProvider>(
      () => _i100.HomeAssignmentProvider(gh<_i163.HomeAssignmentService>()),
    );
  }
}
