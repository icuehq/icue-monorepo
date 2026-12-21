import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:portal/host_session/host_session.dart';

void main() {
  final session = {
    'Token': 'host-token',
    'OrgName': 'icue',
    'OrgType': 'School',
    'TypeOfBusiness': '',
    'LoggedInUser': {
      'Id': 1440,
      'OrganizationId': 131,
      'ZoneId': 212,
      'BranchId': 562,
      'UserName': 'branch-user',
      'Name': 'Test School',
      'Roles': [
        {'Id': 26, 'Name': 'Tnx_Admin'},
      ],
      'Classes': null,
      'Token': 'stale-inner-token',
    },
  };

  test('reads the host login into a UserInfo', () {
    final user = parseHostSession(jsonEncode(session))!;
    expect(user.id, 1440);
    expect(user.organizationId, 131);
    expect(user.zoneId, 212);
    expect(user.branchId, 562);
    expect(user.roles.single.id, 26);
    expect(user.orgType, 'School');
    expect(user.token, 'host-token');
    expect(user.schoolName, 'Test School');
  });

  test('treats a missing or broken host session as signed out', () {
    expect(parseHostSession(null), isNull);
    expect(parseHostSession(''), isNull);
    expect(parseHostSession('not json'), isNull);
    expect(parseHostSession(jsonEncode({...session, 'Token': ''})), isNull);
    expect(parseHostSession(jsonEncode({'Token': 'x'})), isNull);
  });

  test('a host sign-in into another branch or as another user is a change', () {
    final current = parseHostSession(jsonEncode(session));
    Map<String, Object?> inBranch(int branchId) => {
      ...session,
      'LoggedInUser': {
        ...session['LoggedInUser']! as Map<String, Object?>,
        'BranchId': branchId,
      },
    };

    expect(hostSessionChanged(current, current), isFalse);
    expect(
      hostSessionChanged(parseHostSession(jsonEncode(inBranch(563))), current),
      isTrue,
    );
    expect(
      hostSessionChanged(
        parseHostSession(jsonEncode({...session, 'Token': 'new-token'})),
        current,
      ),
      isTrue,
    );
    expect(hostSessionChanged(null, current), isTrue);
    expect(hostSessionChanged(null, null), isFalse);
  });
}
