//@GeneratedMicroModule;ExamsPackageModule;package:exams/src/di/exams_micro_module.module.dart
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint
// coverage:ignore-file

// ignore_for_file: no_leading_underscores_for_library_prefixes

import 'dart:async' as _i687;

import 'package:api_client/api_client.dart' as _i633;
import 'package:exams/src/providers/exam_provider.dart' as _i497;
import 'package:exams/src/services/exam_service.dart' as _i18;
import 'package:injectable/injectable.dart' as _i526;

class ExamsPackageModule extends _i526.MicroPackageModule {
  // initializes the registration of main-scope dependencies inside of GetIt
  @override
  _i687.FutureOr<void> init(_i526.GetItHelper gh) {
    gh.lazySingleton<_i18.ExamService>(
      () => _i18.ExamService(gh<_i633.ApiClient>()),
    );
    gh.lazySingleton<_i497.ExamProvider>(
      () => _i497.ExamProvider(gh<_i18.ExamService>()),
    );
  }
}
