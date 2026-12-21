import 'dart:async';

import 'package:api_client/api_client.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:invites/invites.dart';

class _Service extends Fake implements InvitesService {
  final purposes = <String, Completer<List<String>>>{};
  Completer<List<Invite>>? list;
  bool failList = false;

  @override
  Future<bool> createInvite(NewInvite invite) async => true;

  @override
  Future<List<String>> getVisitorTypes() async => ['Parent'];

  @override
  Future<List<Invite>> getInvites() async {
    if (failList) throw const ServerException();
    return list?.future ?? Future.value(<Invite>[]);
  }

  @override
  Future<List<String>> getPurposeTypes(String visitorType) =>
      (purposes[visitorType] = Completer()).future;
}

const _invite = NewInvite(
  visitorType: 'Parent',
  inviteType: 'Meeting',
  eventDate: '12/28/2026',
  eventTime: '10:00',
  venue: 'Hall',
  invitees: [],
);

void main() {
  late _Service service;
  late InvitesProvider provider;
  setUp(() {
    service = _Service();
    provider = InvitesProvider(service);
  });

  test('a failed refresh still reports the invite as sent', () async {
    service.failList = true;
    expect(await provider.send(_invite), isTrue);
    expect(provider.errorMessage, const ServerException().message);
    expect(provider.isLoading, isFalse);
  });

  test('a late reply for an earlier visitor type is ignored', () async {
    final first = provider.loadPurposeTypes('Parent');
    final second = provider.loadPurposeTypes('Vendor');
    service.purposes['Vendor']!.complete(['Delivery']);
    service.purposes['Parent']!.complete(['Meeting']);
    await Future.wait([first, second]);
    expect(provider.purposeTypes, ['Delivery']);
  });

  test('a failed invite type load does not mark the list as failed', () async {
    final loading = provider.loadPurposeTypes('Parent');
    service.purposes['Parent']!.completeError(const ServerException());
    expect(await loading, const ServerException().message);
    expect(provider.errorMessage, isNull);
  });

  test('clearSession drops data, including replies still in flight', () async {
    service.list = Completer();
    final loading = provider.load();
    await Future<void>.delayed(Duration.zero);
    provider.clearSession();
    service.list!.complete([
      Invite.fromJson(const {'Id': 1}),
    ]);
    await loading;
    expect(provider.invites, isEmpty);
    expect(provider.visitorTypes, isEmpty);
    expect(provider.isLoading, isFalse);
  });
}
