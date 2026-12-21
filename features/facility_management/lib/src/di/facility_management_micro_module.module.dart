//@GeneratedMicroModule;FacilityManagementPackageModule;package:facility_management/src/di/facility_management_micro_module.module.dart
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint
// coverage:ignore-file

// ignore_for_file: no_leading_underscores_for_library_prefixes

import 'dart:async' as _i687;

import 'package:api_client/api_client.dart' as _i633;
import 'package:auth/auth.dart' as _i662;
import 'package:facility_management/src/providers/facility_provider.dart'
    as _i32;
import 'package:facility_management/src/services/facility_service.dart'
    as _i973;
import 'package:injectable/injectable.dart' as _i526;

class FacilityManagementPackageModule extends _i526.MicroPackageModule {
  // initializes the registration of main-scope dependencies inside of GetIt
  @override
  _i687.FutureOr<void> init(_i526.GetItHelper gh) {
    gh.lazySingleton<_i973.FacilityService>(
      () => _i973.FacilityService(gh<_i633.ApiClient>()),
    );
    gh.lazySingleton<_i32.FacilityProvider>(
      () => _i32.FacilityProvider(
        gh<_i973.FacilityService>(),
        gh<_i662.UserLocalStorage>(),
      ),
    );
  }
}
