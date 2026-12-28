import 'package:icue_firebase/icue_firebase.dart' show AssetStatus;
import 'package:inventory/src/models/inventory_assets.g.dart';
import 'package:inventory/src/models/inventory_stock.dart';

export 'inventory_assets.g.dart';

// Assets, custody and maintenance (Inv-6). Parse and display only; rules live in Cloud Functions.

/// Who holds an asset: `staff`, `student` or `department`, by ERP ID.
class AssetCustodian {
  const AssetCustodian(this.type, this.personErpId);

  static AssetCustodian? from(Object? value) => value is Map
      ? AssetCustodian(
          value['type'] as String? ?? 'staff',
          (value['personErpId'] as num).toInt(),
        )
      : null;

  final String type;
  final int personErpId;

  String get label => '$type #$personErpId';
}

/// The asset units of one item in one store, as a line of the Stock list.
/// [available] is what is in the store and usable, registered or not;
/// [issuedTotal] is what is assigned to people.
class AssetStockRow extends InventoryBalance {
  const AssetStockRow({
    required super.storeId,
    required super.itemId,
    required super.available,
    required super.damaged,
    required super.issuedTotal,
    required super.value,
    required this.toRegister,
    required this.inRepair,
    super.isBelowReorderLevel = false,
  }) : super(id: 'asset:$itemId:$storeId', expired: 0, receivedTotal: 0);

  final int toRegister;
  final int inRepair;

  /// What a number alone does not say, e.g. `2 to register · 1 assigned`.
  String get detail => [
    'Asset',
    if (toRegister > 0) '$toRegister to register',
    if (issuedTotal > 0) '${issuedTotal.toInt()} assigned',
    if (inRepair > 0) '$inRepair in repair',
  ].join(' · ');

  AssetStockRow withLowStock(double? reorderLevel) => AssetStockRow(
    storeId: storeId,
    itemId: itemId,
    available: available,
    damaged: damaged,
    issuedTotal: issuedTotal,
    value: value,
    toRegister: toRegister,
    inRepair: inRepair,
    isBelowReorderLevel: reorderLevel != null && available <= reorderLevel,
  );
}

/// One row per item and store. Retired, disposed and lost units are not stock.
List<AssetStockRow> assetStockRows(Iterable<InventoryAsset> assets) {
  final groups = <(String, String), List<InventoryAsset>>{};
  for (final asset in assets) {
    if (asset.isRetired || asset.status == 'lost') continue;
    groups.putIfAbsent((asset.itemId, asset.storeId), () => []).add(asset);
  }
  return [
    for (final MapEntry(key: (itemId, storeId), value: units) in groups.entries)
      AssetStockRow(
        itemId: itemId,
        storeId: storeId,
        available: units
            .where((unit) => unit.status == 'available' || unit.isUnregistered)
            .length
            .toDouble(),
        damaged: units
            .where((unit) => unit.status == 'damaged')
            .length
            .toDouble(),
        issuedTotal: units
            .where((unit) => unit.status == 'assigned')
            .length
            .toDouble(),
        value: units.fold(0, (sum, unit) => sum + (unit.price ?? 0)),
        toRegister: units.where((unit) => unit.isUnregistered).length,
        inRepair: units.where((unit) => unit.inMaintenance).length,
      ),
  ];
}

/// The first 8 characters of [value] as `XXXX-XXXX`; hyphens already there are
/// ignored, so an ID typed with or without one reads the same.
String formatAssetCode(String value) {
  final plain = value.replaceAll('-', '').toUpperCase();
  if (plain.length <= 4) return plain;
  final end = plain.length < 8 ? plain.length : 8;
  return '${plain.substring(0, 4)}-${plain.substring(4, end)}';
}

extension InventoryAssetMembers on InventoryAsset {
  /// The asset ID people read and barcodes carry (`XXXX-XXXX`, from the
  /// document ID). Stored as `code` by `inventory.asset.receive`, so a scan can
  /// find it.
  String get code => formatAssetCode(id);

  bool get isUnregistered => status == AssetStatus.unregistered;
  bool get isRetired => status == 'retired' || status == 'disposed';
  bool get inMaintenance => activeMaintenanceId != null;
}

class PartUsed {
  const PartUsed({required this.itemId, required this.quantity});

  final String itemId;
  final double quantity;
}

extension InventoryMaintenanceMembers on InventoryMaintenance {
  bool get isLive => status != 'completed' && status != 'cancelled';
}
