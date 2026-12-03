import 'package:api_client/api_client.dart';
import 'package:flutter/foundation.dart';
import 'package:injectable/injectable.dart';
import 'package:routes/src/models/routes.dart';
import 'package:routes/src/services/route_road_alignment_service.dart';
import 'package:routes/src/services/route_service.dart';

enum AlignmentStep {
  idle,
  fetchingRaw,
  simplifying,
  snapping,
  preview,
  saving,
  saved,
  error,
}

@injectable
class RouteAlignmentProvider extends ChangeNotifier {
  RouteAlignmentProvider(this._routeService, this._alignmentService);

  final RouteService _routeService;
  final RouteRoadAlignmentService _alignmentService;

  List<Routee> _routes = const [];
  List<Routee> get routes => _routes;

  bool _isLoadingRoutes = false;
  bool get isLoadingRoutes => _isLoadingRoutes;

  Routee? _selectedRoute;
  Routee? get selectedRoute => _selectedRoute;

  AlignmentStep _step = AlignmentStep.idle;
  AlignmentStep get step => _step;

  int _currentBatch = 0;
  int get currentBatch => _currentBatch;

  int _totalBatches = 0;
  int get totalBatches => _totalBatches;

  AlignmentSummary? _summary;
  AlignmentSummary? get summary => _summary;

  String? _errorMessage;
  String? get errorMessage => _errorMessage;

  /// Loads available school routes.
  Future<void> fetchRoutes() async {
    _isLoadingRoutes = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _routes = await _routeService.getBranchRouteNumbers();
    } catch (e, stack) {
      reportError(e, stack, 'RouteAlignmentProvider.fetchRoutes');
      _errorMessage = _describe(e, 'Could not load routes.');
    } finally {
      _isLoadingRoutes = false;
      notifyListeners();
    }
  }

  /// Selects a route and runs the alignment pipeline.
  Future<void> startAlignment(Routee route, {String? apiKey}) async {
    _selectedRoute = route;
    _summary = null;
    _errorMessage = null;
    _step = AlignmentStep.fetchingRaw;
    notifyListeners();

    try {
      // 1. Fetch the recorded default trip.
      final rawCoords = await _routeService.getDefaultRouteCoordinates(
        routeDetailsId: route.id,
      );
      if (rawCoords.isEmpty) {
        _step = AlignmentStep.error;
        _errorMessage =
            'No default trip has been recorded for ${route.routeNo} yet. '
            'Run the route once with GPS tracking, then try again.';
        notifyListeners();
        return;
      }

      // 2. Sanitize and simplify
      _step = AlignmentStep.simplifying;
      notifyListeners();
      final sanitized = _alignmentService.sanitizeCoordinates(rawCoords);
      final simplified = _alignmentService.simplifyRDP(sanitized);

      // 3. Snap to Roads
      _step = AlignmentStep.snapping;
      _currentBatch = 0;
      _totalBatches = 0;
      notifyListeners();

      final snapped = await _alignmentService.snapToRoads(
        simplified,
        apiKey: apiKey,
        onProgress: (current, total) {
          _currentBatch = current;
          _totalBatches = total;
          notifyListeners();
        },
      );

      final encoded = RouteRoadAlignmentService.encodePolyline(snapped);
      _summary = AlignmentSummary(
        rawCount: rawCoords.length,
        sanitizedCount: sanitized.length,
        simplifiedCount: simplified.length,
        snappedCount: snapped.length,
        encodedPolyline: encoded,
        snappedCoordinates: snapped,
      );

      _step = AlignmentStep.preview;
      notifyListeners();
    } catch (e, stack) {
      reportError(e, stack, 'RouteAlignmentProvider.startAlignment');
      _step = AlignmentStep.error;
      _errorMessage = _describe(e, 'Could not align this route.');
      notifyListeners();
    }
  }

  /// Saves the snapped road coordinates back to the database.
  Future<bool> saveAlignment() async {
    final route = _selectedRoute;
    final sum = _summary;
    if (route == null || sum == null) return false;

    _step = AlignmentStep.saving;
    notifyListeners();

    try {
      final success = await _routeService.saveRouteCoordinates(
        routeId: route.id,
        encodedPolyline: sum.encodedPolyline,
        coordinates: sum.snappedCoordinates,
      );

      if (success) {
        _step = AlignmentStep.saved;
        notifyListeners();
        return true;
      } else {
        _step = AlignmentStep.error;
        _errorMessage = 'Failed to persist aligned coordinates to database.';
        notifyListeners();
        return false;
      }
    } catch (e, stack) {
      reportError(e, stack, 'RouteAlignmentProvider.saveAlignment');
      _step = AlignmentStep.error;
      _errorMessage = _describe(e, 'Could not save the aligned route.');
      notifyListeners();
      return false;
    }
  }

  /// A message a school user can act on, never the raw exception text.
  static String _describe(Object error, String fallback) => switch (error) {
    RoadsApiException(:final message) => message,
    NotFoundException() =>
      'Road alignment is not available on the server yet. '
          'Please contact support.',
    ApiException(:final message) when message.isNotEmpty => message,
    _ => '$fallback Please try again.',
  };

  void resetAlignment() {
    _step = AlignmentStep.idle;
    _selectedRoute = null;
    _summary = null;
    _errorMessage = null;
    _currentBatch = 0;
    _totalBatches = 0;
    notifyListeners();
  }
}
