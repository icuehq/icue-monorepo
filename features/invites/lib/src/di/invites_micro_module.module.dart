//@GeneratedMicroModule;InvitesPackageModule;package:invites/src/di/invites_micro_module.module.dart
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint
// coverage:ignore-file

// ignore_for_file: no_leading_underscores_for_library_prefixes

import 'dart:async' as _i687;

import 'package:api_client/api_client.dart' as _i633;
import 'package:injectable/injectable.dart' as _i526;
import 'package:invites/src/providers/invites_provider.dart' as _i626;
import 'package:invites/src/services/invites_service.dart' as _i941;

class InvitesPackageModule extends _i526.MicroPackageModule {
  // initializes the registration of main-scope dependencies inside of GetIt
  @override
  _i687.FutureOr<void> init(_i526.GetItHelper gh) {
    gh.lazySingleton<_i941.InvitesService>(
      () => _i941.InvitesService(gh<_i633.ApiClient>()),
    );
    gh.lazySingleton<_i626.InvitesProvider>(
      () => _i626.InvitesProvider(gh<_i941.InvitesService>()),
    );
  }
}
