//@GeneratedMicroModule;IcuePaymentsPackageModule;package:icue_payments/src/di/icue_payments_micro_module.module.dart
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint
// coverage:ignore-file

// ignore_for_file: no_leading_underscores_for_library_prefixes

import 'dart:async' as _i687;

import 'package:icue_payments/src/services/pending_order_store.dart' as _i539;
import 'package:injectable/injectable.dart' as _i526;
import 'package:local_storage/local_storage.dart' as _i486;

class IcuePaymentsPackageModule extends _i526.MicroPackageModule {
  // initializes the registration of main-scope dependencies inside of GetIt
  @override
  _i687.FutureOr<void> init(_i526.GetItHelper gh) {
    gh.lazySingleton<_i539.PendingOrderStore>(
      () => _i539.PendingOrderStore(gh<_i486.StorageService>()),
    );
  }
}
