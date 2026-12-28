import 'package:flutter_test/flutter_test.dart';
import 'package:inventory/src/models/inventory_masters.dart';
import 'package:inventory/src/services/master_defaults.dart';
import 'package:inventory/src/ui/masters/items/sample_items.dart';

void main() {
  test('every sample uses a default category and unit', () {
    for (final sample in sampleItems) {
      expect(defaultCategoryNames, contains(sample.category));
      expect(defaultUnitNames, contains(sample.unit));
    }
  });

  test('picks only a sample whose category and unit the store has', () {
    final categories = [
      InventoryCategory.fromMap('c1', {'name': 'uniforms', 'storeId': 's1'}),
    ];
    final units = [
      InventoryUnit.fromMap('u1', {'name': 'Set', 'storeId': 's1'}),
    ];
    final next = nextSampleItem(
      start: 0,
      storeIds: ['s1'],
      categories: categories,
      units: units,
      items: const [],
    );
    expect(next?.sample.category, 'Uniforms');
    expect(next?.categoryId, 'c1');
    expect(next?.unit, 'Set');

    final none = nextSampleItem(
      start: 0,
      storeIds: ['s1'],
      categories: categories,
      units: const [],
      items: const [],
    );
    expect(none, isNull);
  });
}
