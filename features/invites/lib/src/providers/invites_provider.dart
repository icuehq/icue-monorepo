import 'package:api_client/api_client.dart';
import 'package:flutter/foundation.dart';
import 'package:injectable/injectable.dart';
import 'package:invites/src/models/invite.dart';
import 'package:invites/src/services/invites_service.dart';

@lazySingleton
class InvitesProvider extends ChangeNotifier {
  InvitesProvider(this._service);

  final InvitesService _service;

  bool _isLoading = false;
  String? _errorMessage;
  List<String> _visitorTypes = <String>[];
  List<String> _purposeTypes = <String>[];
  List<Invite> _invites = <Invite>[];

  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  List<String> get visitorTypes => _visitorTypes;
  List<String> get purposeTypes => _purposeTypes;
  List<Invite> get invites => _invites;

  /// Bumped on logout or branch switch so late replies are dropped.
  int _session = 0;
  String? _purposeVisitorType;

  /// Drops everything loaded for the previous user or branch.
  void clearSession() {
    _session++;
    _isLoading = false;
    _errorMessage = null;
    _visitorTypes = <String>[];
    _purposeTypes = <String>[];
    _purposeVisitorType = null;
    _invites = <Invite>[];
    notifyListeners();
  }

  /// Loads the invite list, and the visitor types once.
  Future<void> load() async {
    final session = _session;
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();
    try {
      if (_visitorTypes.isEmpty) {
        final types = await _service.getVisitorTypes();
        if (session != _session) return;
        _visitorTypes = types;
      }
      final invites = await _service.getInvites();
      if (session != _session) return;
      _invites = invites;
    } catch (e, stack) {
      reportError(e, stack, 'InvitesProvider.load');
      if (session == _session) _errorMessage = _message(e);
    }
    if (session != _session) return;
    _isLoading = false;
    notifyListeners();
  }

  /// Loads the invite types offered for [visitorType]. Returns why it failed,
  /// if it did; [errorMessage] is left to the invite list.
  Future<String?> loadPurposeTypes(String visitorType) async {
    final session = _session;
    _purposeVisitorType = visitorType;
    _purposeTypes = <String>[];
    notifyListeners();
    // A slower reply for an earlier selection is ignored.
    bool stale() => session != _session || visitorType != _purposeVisitorType;
    try {
      final types = await _service.getPurposeTypes(visitorType);
      if (stale()) return null;
      _purposeTypes = types;
    } catch (e, stack) {
      reportError(e, stack, 'InvitesProvider.loadPurposeTypes');
      return stale() ? null : _message(e);
    }
    notifyListeners();
    return null;
  }

  /// Sends the invite and refreshes the list. True once the invite is created,
  /// even if the refresh fails, so that it is not sent twice.
  Future<bool> send(NewInvite invite) async {
    final session = _session;
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();
    var sent = false;
    try {
      sent = await _service.createInvite(invite);
      if (sent) {
        final invites = await _service.getInvites();
        if (session == _session) _invites = invites;
      }
    } catch (e, stack) {
      reportError(e, stack, 'InvitesProvider.send');
      if (session == _session) _errorMessage = _message(e);
    }
    if (session == _session) {
      _isLoading = false;
      notifyListeners();
    }
    return sent;
  }

  static String _message(Object error) => error is ApiException
      ? error.message
      : 'Something went wrong. Please try again.';
}
