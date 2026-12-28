import 'package:flutter_test/flutter_test.dart';
import 'package:inventory/src/ui/assets/registry/widgets/sample_assets.dart';

void main() {
  test('sample details follow the asset name', () {
    expect(sampleAssetFor('Compound Microscope').make, 'Olympus');
    expect(sampleAssetFor('Dell Latitude Laptop').model, 'Latitude 3440');
    expect(sampleAssetFor('Student Desk').make, 'Sample make');
  });
}
