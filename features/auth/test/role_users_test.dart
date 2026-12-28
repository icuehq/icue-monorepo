import 'package:auth/auth.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('an employee is identified by their login account', () {
    final user = RoleUser.fromEmployee({
      'Id': 198,
      'UserInfoId': 1048,
      'Name': 'Asha',
    });
    expect(user.id, 1048);
    expect(user.displayName, 'Asha');
  });
}
