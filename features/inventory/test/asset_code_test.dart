import 'package:flutter_test/flutter_test.dart';
import 'package:inventory/src/models/inventory_assets.dart';

void main() {
  test('asset IDs read as XXXX-XXXX however they are typed', () {
    expect(formatAssetCode('HJjYAB4AO2hcDtFpd458'), 'HJJY-AB4A');
    expect(formatAssetCode('hjjyab4a'), 'HJJY-AB4A');
    expect(formatAssetCode('hjjy-ab4a'), 'HJJY-AB4A');
  });
}
