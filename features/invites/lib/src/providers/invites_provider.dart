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

  /// Loads the invite list, and the two dropdown lists once.
  Future<void> load() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();
    try {
      if (_visitorTypes.isEmpty) {
        _visitorTypes = await _service.getVisitorTypes();
      }
      _invites = await _service.getInvites();
    } catch (e, stack) {
      reportError(e, stack, 'InvitesProvider.load');
      _errorMessage = e.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Loads the invite types offered for [visitorType].
  Future<void> loadPurposeTypes(String visitorType) async {
    _purposeTypes = <String>[];
    notifyListeners();
    try {
      _purposeTypes = await _service.getPurposeTypes(visitorType);
    } catch (e, stack) {
      reportError(e, stack, 'InvitesProvider.loadPurposeTypes');
      _errorMessage = e.toString();
    }
    notifyListeners();
  }

  /// Sends the invite and refreshes the list. Returns true on success.
  Future<bool> send(NewInvite invite) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();
    try {
      final ok = await _service.createInvite(invite);
      if (ok) _invites = await _service.getInvites();
      return ok;
    } catch (e, stack) {
      reportError(e, stack, 'InvitesProvider.send');
      _errorMessage = e.toString();
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }
}
