//@GeneratedMicroModule;LeavesPackageModule;package:leaves/src/di/leaves_micro_module.module.dart
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint
// coverage:ignore-file

// ignore_for_file: no_leading_underscores_for_library_prefixes

import 'dart:async' as _i687;

import 'package:api_client/api_client.dart' as _i633;
import 'package:auth/auth.dart' as _i662;
import 'package:injectable/injectable.dart' as _i526;
import 'package:leaves/src/providers/leave_provider.dart' as _i557;
import 'package:leaves/src/services/leave_service.dart' as _i191;

class LeavesPackageModule extends _i526.MicroPackageModule {
  // initializes the registration of main-scope dependencies inside of GetIt
  @override
  _i687.FutureOr<void> init(_i526.GetItHelper gh) {
    gh.lazySingleton<_i191.LeaveService>(
      () => _i191.LeaveService(gh<_i633.ApiClient>(instanceName: 'hrms')),
    );
    gh.lazySingleton<_i557.LeaveProvider>(
      () => _i557.LeaveProvider(
        gh<_i191.LeaveService>(),
        gh<_i662.UserLocalStorage>(),
      ),
    );
  }
}
