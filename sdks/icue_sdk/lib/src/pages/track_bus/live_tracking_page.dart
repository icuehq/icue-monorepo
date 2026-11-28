import 'dart:async';

import 'package:bus_tracking_core/bus_tracking_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:icue_sdk/src/dialogs/tracking_info_dialog.dart';
import 'package:icue_sdk/src/models/live_data.dart';
import 'package:icue_sdk/src/models/user.dart';
import 'package:icue_sdk/src/models/vehicle_location.dart';
import 'package:icue_sdk/src/providers/user_provider.dart';
import 'package:icue_sdk/src/providers/vehicle_provider.dart';
import 'package:icue_sdk/src/services/live_tracking_controller.dart';
import 'package:icue_sdk/src/widgets/page_wrapper.dart';
import 'package:icue_sdk/src/widgets/tracking_overlays.dart';
import 'package:provider/provider.dart';

class LiveTrackingPage extends StatefulWidget {
  const LiveTrackingPage({super.key});

  @override
  State<LiveTrackingPage> createState() => _LiveTrackingPageState();
}

class _LiveTrackingPageState extends State<LiveTrackingPage>
    with TickerProviderStateMixin {
  bool _dialogShown = false;
  LiveTrackingController? _trackingController;
  late final UserProvider _userProvider;
  late final VehicleProvider _vehicleProv;

  @override
  void initState() {
    super.initState();
    _vehicleProv = context.read<VehicleProvider>();
    _userProvider = context.read<UserProvider>();

    if (_userProvider.user != null) {
      _initTrackingController(_userProvider.user!);
    } else {
      _userProvider.addListener(_onUserChanged);
    }
  }

  @override
  void dispose() {
    _userProvider.removeListener(_onUserChanged);
    _vehicleProv.removeListener(_onData);
    _trackingController?.dispose();
    super.dispose();
  }

  void _onUserChanged() {
    if (_userProvider.user != null && _trackingController == null) {
      _userProvider.removeListener(_onUserChanged);
      _initTrackingController(_userProvider.user!);
    }
  }

  void _initTrackingController(User student) {
    _trackingController = LiveTrackingController(
      provider: _vehicleProv,
      vsync: this,
      student: student,
    );
    _trackingController!.init();
    unawaited(_loadIcons());
    _vehicleProv.addListener(_onData);
    if (mounted) setState(() {});
  }

  Future<void> _loadIcons() async {
    try {
      final list = await Future.wait<BitmapDescriptor>([
        BitmapDescriptor.asset(
          ImageConfiguration.empty,
          height: 30,
          'assets/bus.webp',
          package: 'icue_sdk',
        ),
        BitmapDescriptor.asset(
          ImageConfiguration.empty,
          height: 40,
          'assets/bus-disable.webp',
          package: 'icue_sdk',
        ),
        BitmapDescriptor.asset(
          const ImageConfiguration(size: Size(45, 45)),
          'assets/school.png',
          package: 'icue_sdk',
        ),
        BitmapDescriptor.asset(
          const ImageConfiguration(size: Size(45, 45)),
          'assets/student-map.png',
          package: 'icue_sdk',
        ),
      ]);
      if (!mounted || _trackingController == null) return;
      _trackingController!.updateIcons(
        bus: list[0],
        busOff: list[1],
        school: list[2],
        student: list[3],
      );
    } catch (e) {
      debugPrint('Error loading map icons: $e');
    }
  }

  void _onData() {
    if (!mounted) return;
    _showErrorDialogsIfNeeded();
  }

  void _showErrorDialogsIfNeeded() {
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      try {
        final route = ModalRoute.of(context);
        if (route == null || !route.isCurrent || !route.isActive) {
          return;
        }

        if (!_dialogShown &&
            (_vehicleProv.routeEnded || !_vehicleProv.isTrackingAvailable) &&
            _vehicleProv.errorMessage != null &&
            route.isCurrent) {
          _dialogShown = true;
          unawaited(
            showTrackingInfoDialog(context, _vehicleProv.errorMessage ?? ''),
          );
        }
      } catch (e) {
        debugPrint('ModalRoute not ready: $e');
      }
    });
  }

  LatLng _getInitialCameraTarget(User? student, LiveData? liveData) {
    if (liveData != null && liveData.coordinates.length >= 2) {
      return LatLng(liveData.coordinates[0], liveData.coordinates[1]);
    }
    if (student != null &&
        student.schoolPoint != null &&
        student.schoolPoint!.length >= 2) {
      return LatLng(student.schoolPoint![0], student.schoolPoint![1]);
    }
    return const LatLng(17.4065, 78.4772);
  }

  @override
  Widget build(BuildContext context) {
    final student = _userProvider.user;
    final controller = _trackingController;

    return SafeArea(
      top: false,
      child: Scaffold(
        backgroundColor: Theme.of(context).primaryColor,
        appBar: AppBar(
          title: const Text('Live Tracking'),
          actions: [
            Selector<VehicleProvider, bool>(
              selector: (context, prov) => prov.isTrackingAvailable,
              builder: (context, isAvailable, child) =>
                  TrackingNotificationsButton(
                student: student,
                isTrackingAvailable: isAvailable,
              ),
            ),
          ],
        ),
        bottomNavigationBar:
            Selector<VehicleProvider, (LiveData?, bool, VehicleLocation?)>(
          selector: (context, prov) => (
            prov.liveData,
            prov.isTrackingAvailable,
            prov.vehicleLocation,
          ),
          builder: (context, data, child) {
            final (live, isTracking, vehicleLoc) = data;
            return TrackingInfoPanel(
              student: student,
              liveData: live,
              isTrackingAvailable: isTracking,
              vehicleLocation: vehicleLoc,
            );
          },
        ),
        body: PageWrapper(
          child: controller == null
              ? const Center(child: CircularProgressIndicator())
              : ValueListenableBuilder<bool>(
                  valueListenable: controller.isLoadingNotifier,
                  builder: (context, isLoading, _) => LiveBusMap(
                    animator: controller.animator,
                    initialTarget: _getInitialCameraTarget(
                      student,
                      _vehicleProv.liveData,
                    ),
                    loading: isLoading,
                  ),
                ),
        ),
      ),
    );
  }
}
