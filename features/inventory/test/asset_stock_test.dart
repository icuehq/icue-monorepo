import 'package:flutter_test/flutter_test.dart';
import 'package:inventory/src/models/inventory_assets.dart';

InventoryAsset _asset(String id, String status) => InventoryAsset.fromMap(id, {
  'itemId': 'laptop',
  'storeId': 's1',
  'status': status,
  'price': 100,
});

void main() {
  test('asset units make one stock row; written-off units are left out', () {
    final row = assetStockRows([
      _asset('a', 'unregistered'),
      _asset('b', 'available'),
      _asset('c', 'assigned'),
      _asset('d', 'retired'),
      _asset('e', 'lost'),
    ]).single;
    expect(row.available, 2);
    expect(row.value, 300);
    expect(row.detail, 'Asset · 1 to register · 1 assigned');
    expect(row.withLowStock(2).isBelowReorderLevel, isTrue);
    expect(row.withLowStock(1).isBelowReorderLevel, isFalse);
  });
}
