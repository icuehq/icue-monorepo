import 'package:flutter_test/flutter_test.dart';
import 'package:inventory/src/models/inventory_assets.dart';
import 'package:inventory/src/ui/assets/shared/staff_directory.dart';

void main() {
  test('a holder shows by name, else by ID', () {
    const names = {7: 'Asha'};
    expect(holderName(const AssetCustodian('staff', 7), names), 'Asha');
    expect(holderName(const AssetCustodian('staff', 9), names), 'Staff #9');
    expect(
      holderName(const AssetCustodian('department', 7), names),
      'Department #7',
    );
  });
}
