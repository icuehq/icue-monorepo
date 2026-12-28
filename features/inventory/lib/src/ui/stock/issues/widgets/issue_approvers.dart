import 'package:auth/auth.dart';
import 'package:icue_firebase/icue_firebase.dart';
import 'package:inventory/src/models/inventory_masters.dart';
import 'package:inventory/src/ui/shared/widgets/person_search_field.dart';

/// Employees of each approving role (Node `listOrgEmployees`), for their names.
/// A role that cannot be read is left out, and its people show by ID.
Future<Map<int, List<RoleUser>>> loadApproverRoles(
  AuthProvider auth,
  List<CategoryApprover> approvers,
) async {
  final byRole = <int, List<RoleUser>>{};
  for (final approver in approvers) {
    try {
      byRole[approver.roleId] = await auth.orgEmployees(approver.roleId);
    } catch (error, stack) {
      logError(error, stack, 'Loading approver names');
    }
  }
  return byRole;
}

/// A person by ERP ID: their name when an approving role lists them.
String personName(String id, Map<int, List<RoleUser>> byRole) {
  for (final users in byRole.values) {
    for (final user in users) {
      if ('${user.id}' == id && user.displayName.isNotEmpty) {
        return user.displayName;
      }
    }
  }
  final number = int.tryParse(id);
  return number == null ? id : staffDisplayName(number);
}

/// Who can approve a pending request. The requester never approves their own.
String approverList(
  List<CategoryApprover> approvers,
  Map<int, List<RoleUser>> byRole,
  String requesterId,
) {
  if (approvers.isEmpty) {
    return 'Any staff member (no approver is set for this category)';
  }
  final ids = <String>{
    for (final approver in approvers)
      if (approver.userIds.isNotEmpty)
        ...approver.userIds
      else
        for (final user in byRole[approver.roleId] ?? const <RoleUser>[])
          '${user.id}',
  }..remove(requesterId);
  return ids.isEmpty
      ? 'People with the approver role'
      : ids.map((id) => personName(id, byRole)).join(', ');
}
