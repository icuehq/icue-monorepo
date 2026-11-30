import 'dart:async';

import 'package:auth/auth.dart';
import 'package:bus_tracking_core/bus_tracking_core.dart';
import 'package:flutter/scheduler.dart';
import 'package:go_router/go_router.dart';
import 'package:icue_ui/icue_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:parent_l10n/parent_l10n.dart';
import 'package:parent_transport/src/providers/parent_tracking_provider.dart';
import 'package:parent_transport/src/ui/widgets/live_map.dart';
import 'package:parent_transport/src/ui/widgets/route_notifications_dialog.dart';
import 'package:provider/provider.dart';

/// Live bus map of the selected student with adaptive foreground polling
/// (10 s stopped, 3 s near stop, 5 s normal).
class TrackBusPage extends StatefulWidget {
  const TrackBusPage({super.key});

  @override
  State<TrackBusPage> createState() => _TrackBusPageState();
}

class _TrackBusPageState extends State<TrackBusPage>
    with WidgetsBindingObserver {
  bool _pollingActive = false;
  int _sessionId = 0;
  bool _messageShown = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    SchedulerBinding.instance.addPostFrameCallback((_) => _start());
  }

  @override
  void dispose() {
    _stop();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _start();
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      _stop();
    }
  }

  void _stop() {
    _pollingActive = false;
    _sessionId++;
  }

  void _start() {
    if (!mounted) return;
    _stop();
    _pollingActive = true;
    _messageShown = false;
    final session = _sessionId;
    final provider = context.read<ParentTrackingProvider>()..reset();
    unawaited(_pollLoop(provider, session));
  }

  Future<void> _pollLoop(ParentTrackingProvider provider, int session) async {
    var first = true;
    while (mounted && _pollingActive && session == _sessionId) {
      final stopwatch = Stopwatch()..start();
      await provider.refresh(polling: !first);
      first = false;
      if (!mounted || !_pollingActive || session != _sessionId) break;
      if (provider.status == TrackingStatus.notStarted ||
          provider.status == TrackingStatus.completed ||
          provider.status == TrackingStatus.unavailable) {
        _pollingActive = false;
        break;
      }
      final wait = provider.nextPollInterval() - stopwatch.elapsed;
      if (wait > Duration.zero) {
        await Future<void>.delayed(wait);
      }
    }
  }

  String? _messageFor(ParentTrackingProvider provider) {
    final l10n = ParentLocalizations.of(context);
    return switch (provider.status) {
      TrackingStatus.notStarted => l10n.routeNotStarted,
      TrackingStatus.completed => l10n.routeCompleted,
      TrackingStatus.unavailable =>
        provider.message ?? l10n.trackingUnavailable,
      _ => null,
    };
  }

  void _showMessageOnce(ParentTrackingProvider provider) {
    final message = _messageFor(provider);
    if (message == null || _messageShown) return;
    _messageShown = true;
    _stop();
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (_) => TrackingMessageDialog(
          message: message,
          onClose: (context) {
            Navigator.of(context, rootNavigator: true).pop();
            context.go('/');
          },
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ParentTrackingProvider>();
    final auth = context.watch<ParentAuthProvider>();
    final student = auth.selectedStudent;
    final l10n = ParentLocalizations.of(context);
    _showMessageOnce(provider);

    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.primary,
      appBar: AppBar(
        title: Text(l10n.liveTracking),
        bottom: IcueContextBar(label: student?.name),
        actions: [
          if (provider.isLive && (student?.showNotification ?? false))
            _NotificationsButton(
              unread: provider.liveData?.msgAvailable ?? false,
              routeTrackId: provider.routeTrackId,
            ),
        ],
      ),
      bottomNavigationBar:
          provider.isLive &&
              student != null &&
              (student.showRoutePanel ?? false)
          ? TrackingInfoCard(
              pickPoint: student.pickPoint ?? '',
              routeNo: provider.routeNo,
              showEta: student.showEta ?? false,
              etaValue: provider.liveData?.etaValue,
              driverMobile: (student.showContactNo ?? false)
                  ? provider.driverMobile
                  : null,
            )
          : null,
      body: IcueSheetBody(
        loading: student == null,
        child: student == null
            ? const SizedBox.shrink()
            : LiveMap(
                data: provider.liveData,
                student: student,
                loading: provider.liveData == null,
                pollInterval: provider.nextPollInterval(),
              ),
      ),
    );
  }
}

class _NotificationsButton extends StatelessWidget {
  const _NotificationsButton({
    required this.unread,
    required this.routeTrackId,
  });

  final bool unread;
  final int routeTrackId;

  @override
  Widget build(BuildContext context) => IconButton(
    icon: Badge(
      smallSize: 12,
      backgroundColor: unread ? Colors.green : Colors.red,
      child: const Icon(Icons.notifications_none_outlined, size: 28),
    ),
    onPressed: () => showDialog<void>(
      context: context,
      builder: (_) => RouteNotificationsDialog(routeTrackId: routeTrackId),
    ),
  );
}
