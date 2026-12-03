// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format width=80

// **************************************************************************
// InjectableConfigGenerator
// **************************************************************************

// ignore_for_file: type=lint
// coverage:ignore-file

// ignore_for_file: no_leading_underscores_for_library_prefixes

import 'package:announcements/announcements.dart' as _i967;
import 'package:api_client/api_client.dart' as _i633;
import 'package:attendance/attendance.dart' as _i305;
import 'package:auth/auth.dart' as _i662;
import 'package:drivers/drivers.dart' as _i359;
import 'package:drop_boarding/drop_boarding.dart' as _i516;
import 'package:exams/exams.dart' as _i830;
import 'package:expenses/expenses.dart' as _i398;
import 'package:gatepass/gatepass.dart' as _i973;
import 'package:get_it/get_it.dart' as _i174;
import 'package:home_assignments/home_assignments.dart' as _i539;
import 'package:icueadmin/features/home/home_view_model.dart' as _i717;
import 'package:injectable/injectable.dart' as _i526;
import 'package:inventory/inventory.dart' as _i781;
import 'package:leaves/leaves.dart' as _i804;
import 'package:local_storage/local_storage.dart' as _i486;
import 'package:logbook/logbook.dart' as _i668;
import 'package:reports/reports.dart' as _i363;
import 'package:routes/routes.dart' as _i678;
import 'package:school_library/school_library.dart' as _i489;
import 'package:tracking/tracking.dart' as _i843;
import 'package:vehicles/vehicles.dart' as _i107;

extension GetItInjectableX on _i174.GetIt {
  // initializes the registration of main-scope dependencies inside of GetIt
  Future<_i174.GetIt> init({
    String? environment,
    _i526.EnvironmentFilter? environmentFilter,
  }) async {
    final gh = _i526.GetItHelper(this, environment, environmentFilter);
    await _i633.ApiClientPackageModule().init(gh);
    await _i486.LocalStoragePackageModule().init(gh);
    await _i662.AuthPackageModule().init(gh);
    await _i359.DriversPackageModule().init(gh);
    await _i107.VehiclesPackageModule().init(gh);
    await _i678.RoutesPackageModule().init(gh);
    await _i967.AnnouncementsPackageModule().init(gh);
    await _i305.AttendancePackageModule().init(gh);
    await _i516.DropBoardingPackageModule().init(gh);
    await _i398.ExpensesPackageModule().init(gh);
    await _i973.GatepassPackageModule().init(gh);
    await _i668.LogbookPackageModule().init(gh);
    await _i363.ReportsPackageModule().init(gh);
    await _i843.TrackingPackageModule().init(gh);
    await _i830.ExamsPackageModule().init(gh);
    await _i539.HomeAssignmentsPackageModule().init(gh);
    await _i804.LeavesPackageModule().init(gh);
    await _i781.InventoryPackageModule().init(gh);
    await _i489.SchoolLibraryPackageModule().init(gh);
    gh.factory<_i717.HomeViewModel>(
      () => _i717.HomeViewModel(gh<_i633.ApiClient>()),
    );
    return this;
  }
}
