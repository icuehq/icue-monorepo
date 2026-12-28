import 'package:auth/auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:inventory/src/models/inventory_masters.dart';
import 'package:inventory/src/ui/stock/issues/widgets/issue_approvers.dart';

void main() {
  const byRole = {
    7: [
      RoleUser(id: 1, displayName: 'Asha'),
      RoleUser(id: 2, displayName: 'Ravi'),
    ],
  };

  test('lists the role or the picked people, never the requester', () {
    const wholeRole = [CategoryApprover(roleId: 7, userIds: [])];
    expect(approverList(wholeRole, byRole, '2'), 'Asha');
    const picked = [
      CategoryApprover(roleId: 7, userIds: ['2', '9']),
    ];
    expect(approverList(picked, byRole, '1'), 'Ravi, Staff #9');
    expect(approverList(const [], byRole, '1'), startsWith('Any staff'));
  });
}
