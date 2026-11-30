import 'package:bus_tracking_core/bus_tracking_core.dart';
import 'package:icue_sdk/src/dialogs/notifications_dialog.dart';
import 'package:icue_sdk/src/models/live_data.dart';
import 'package:icue_sdk/src/models/user.dart';
import 'package:icue_sdk/src/models/vehicle_location.dart';
import 'package:icue_sdk/src/providers/notifications_provider.dart';
import 'package:icue_sdk/src/providers/user_provider.dart';
import 'package:icue_sdk/src/providers/vehicle_provider.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// App-bar bell that opens the route notifications dialog.
class TrackingNotificationsButton extends StatelessWidget {
  const TrackingNotificationsButton({
    required this.student,
    required this.isTrackingAvailable,
    super.key,
  });

  final User? student;
  final bool isTrackingAvailable;

  @override
  Widget build(BuildContext context) {
    if (!isTrackingAvailable || student?.showNotification != true) {
      return const SizedBox.shrink();
    }

    return Selector<VehicleProvider, (bool?, int?)>(
      selector: (context, prov) =>
          (prov.liveData?.msgAvailable, prov.liveData?.routeTrackId),
      builder: (context, value, _) {
        final msgAvailable = value.$1;
        final routeTrackId = value.$2;
        return Stack(
          alignment: Alignment.topRight,
          children: [
            IconButton(
              icon: const Icon(Icons.notifications_none_outlined, size: 40),
              onPressed: () => showDialog<void>(
                context: context,
                builder: (_) => MultiProvider(
                  providers: [
                    ChangeNotifierProvider.value(
                      value: context.read<NotificationsProvider>(),
                    ),
                    ChangeNotifierProvider.value(
                      value: context.read<UserProvider>(),
                    ),
                  ],
                  child: NotificationsDialog(routeTrackId: routeTrackId ?? 0),
                ),
              ),
            ),
            Positioned(
              left: 30,
              top: 10,
              child: CircleAvatar(
                radius: 7,
                backgroundColor:
                    msgAvailable == true ? Colors.green : Colors.red,
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Bottom route/ETA/driver card.
class TrackingInfoPanel extends StatelessWidget {
  const TrackingInfoPanel({
    required this.student,
    required this.liveData,
    required this.isTrackingAvailable,
    required this.vehicleLocation,
    super.key,
  });

  final User? student;
  final LiveData? liveData;
  final bool isTrackingAvailable;
  final VehicleLocation? vehicleLocation;

  @override
  Widget build(BuildContext context) {
    final s = student;
    final live = liveData;
    if (!isTrackingAvailable || s == null || s.showRoutePanel != true) {
      return const SizedBox.shrink();
    }
    return TrackingInfoCard(
      bottomSafeArea: false,
      pickPoint: s.pickPoint ?? '-',
      showEta: s.showEta ?? false,
      routeNo: live?.routeNo ?? '-',
      driverMobile: s.showContactNo == true
          ? '${vehicleLocation?.driverData?.mobile ?? ''}'
          : null,
      etaValue: live?.etaValue,
    );
  }
}
