import 'package:icue_firebase/icue_firebase.dart';
import 'package:injectable/injectable.dart';
import 'package:inventory/src/models/inventory_masters.dart';
import 'package:inventory/src/models/inventory_stock.dart';
import 'package:inventory/src/services/master_defaults.dart';

/// Inventory masters: reads and master writes go to Firestore.
@lazySingleton
class InventoryService {
  // A store manager works only in the stores assigned to them (`inventoryStores/{id}.managerId`); everyone else sees all.
  String? _userId;
  bool _restricted = false;
  List<InventoryStore>? _assigned;

  /// Set on sign-in. A [restricted] user reads only stores whose manager is [userId], and every list is
  /// narrowed to those stores.
  /// Forgets the assigned stores; call when the signed-in user or branch changes.
  void clearCache() => _assigned = null;

  void scopeTo({required String? userId, required bool restricted}) {
    _userId = userId;
    _restricted = restricted;
    _assigned = null;
  }

  bool get restricted => _restricted;

  /// The IDs of the stores a restricted user works in; null for everyone else (no narrowing).
  Future<List<String>?> assignedStoreIds() async => _restricted
      ? [for (final store in _assigned ?? await stores()) store.id]
      : null;

  /// `storeId` equals or is one of [ids] (Firestore allows 30 values); a user with no store matches nothing.
  Query<Map<String, dynamic>> inStores(
    Query<Map<String, dynamic>> query,
    List<String> ids,
  ) => ids.length == 1
      ? query.where('storeId', isEqualTo: ids.single)
      : query.where(
          'storeId',
          whereIn: ids.isEmpty ? ['-'] : ids.take(30).toList(),
        );

  Future<List<T>> _all<T>(
    String path,
    T Function(String id, Map<String, dynamic> data) parse,
  ) async {
    final snapshot = await (await branchCollection(path)).get();
    return [
      for (final document in snapshot.docs) parse(document.id, document.data()),
    ];
  }

  /// [documents] newest first; a just-written one has no server time yet, so it sorts first.
  List<QueryDocumentSnapshot<Map<String, dynamic>>> _newestFirst(
    Iterable<QueryDocumentSnapshot<Map<String, dynamic>>> documents,
  ) => [...documents]
    ..sort((left, right) {
      final leftAt = left.data()['createdAt'] as Timestamp?;
      final rightAt = right.data()['createdAt'] as Timestamp?;
      if (leftAt == null || rightAt == null) {
        return leftAt == rightAt ? 0 : (leftAt == null ? -1 : 1);
      }
      return rightAt.compareTo(leftAt);
    });

  /// Categories newest first; search and filters run in the client.
  Future<List<InventoryCategory>> categories() async {
    final assigned = await assignedStoreIds();
    final snapshot = await (await branchCollection('inventoryCategories'))
        .get();
    return [
      for (final document in _newestFirst(snapshot.docs))
        if (assigned == null || assigned.contains(document.data()['storeId']))
          InventoryCategory.fromMap(document.id, document.data()),
    ];
  }

  /// Units newest first; search and filters run in the client.
  Future<List<InventoryUnit>> units() async {
    final assigned = await assignedStoreIds();
    final snapshot = await (await branchCollection('inventoryUnits')).get();
    return [
      for (final document in _newestFirst(snapshot.docs))
        if (assigned == null || assigned.contains(document.data()['storeId']))
          InventoryUnit.fromMap(document.id, document.data()),
    ];
  }

  /// Stores of the branch; a store manager gets only their own.
  Future<List<InventoryStore>> stores() async {
    final collection = await branchCollection('inventoryStores');
    final snapshot =
        await (_restricted
                ? collection.where('managerId', isEqualTo: _userId)
                : collection)
            .get();
    final stores = [
      for (final document in _newestFirst(snapshot.docs))
        InventoryStore.fromMap(document.id, document.data()),
    ];
    if (_restricted) _assigned = stores;
    return stores;
  }

  Future<Query<Map<String, dynamic>>> _itemsQuery({
    String? categoryId,
    String? storeId,
  }) async {
    Query<Map<String, dynamic>> query = await branchCollection(
      'inventoryItems',
    );
    if (categoryId != null) {
      query = query.where('categoryId', isEqualTo: categoryId);
    }
    final assigned = storeId != null ? [storeId] : await assignedStoreIds();
    if (assigned != null) query = inStores(query, assigned);
    return query.orderBy('createdAt', descending: true);
  }

  /// A page of items, newest first, optionally within [categoryId] (Firestore query).
  Future<PagedResult<InventoryItem>> items({
    String? categoryId,
    String? storeId,
    DocumentSnapshot<Map<String, dynamic>>? after,
  }) async => fetchPage(
    await _itemsQuery(categoryId: categoryId, storeId: storeId),
    (document) => InventoryItem.fromMap(document.id, document.data()!),
    after: after,
  );

  /// Text search: whole words and typed prefixes through the `search` database on web; elsewhere (no text search)
  /// the items are read and matched by name in the client, so it fits a few thousand items.
  Future<({List<InventoryItem> items, bool hasMore})> searchItems(
    String query, {
    String? categoryId,
    String? storeId,
    int offset = 0,
    int limit = 25,
  }) async {
    if (!textSearchSupported) {
      final needle = query.trim().toLowerCase();
      final snapshot = await (await _itemsQuery(
        categoryId: categoryId,
        storeId: storeId,
      )).get();
      final matches = [
        for (final document in snapshot.docs)
          if ('${document.data()['name']}'.toLowerCase().contains(needle))
            InventoryItem.fromMap(document.id, document.data()),
      ];
      return (
        items: matches.skip(offset).take(limit).toList(),
        hasMore: matches.length > offset + limit,
      );
    }
    final assigned = storeId != null ? [storeId] : await assignedStoreIds();
    final page = await searchMirror(
      'inventoryItems',
      query,
      sortField: 'createdAt',
      descending: true,
      categoryIds: categoryId == null ? null : [categoryId],
      storeIds: assigned,
      offset: offset,
      limit: limit,
    );
    return (
      items: [
        for (final row in page.rows) InventoryItem.fromMap(row.id, row.data),
      ],
      hasMore: page.hasMore,
    );
  }

  /// How many of each item are in stock: the available balances of counted items, the assets still in use for individually tracked ones.
  Future<Map<String, double>> inStock(Iterable<InventoryItem> items) async {
    final totals = {for (final item in items) item.id: 0.0};
    final counted = [
      for (final item in items)
        if (item.tracking != Tracking.asset) item.id,
    ];
    final tracked = [
      for (final item in items)
        if (item.tracking == Tracking.asset) item.id,
    ];
    for (var start = 0; start < counted.length; start += 30) {
      final balances = await (await branchCollection('inventoryBalances'))
          .where('itemId', whereIn: counted.skip(start).take(30).toList())
          .get();
      for (final balance in balances.docs) {
        final data = balance.data();
        totals[data['itemId'] as String] = roundQuantity(
          totals[data['itemId']]! + readDouble(data['quantityAvailable']),
        );
      }
    }
    for (var start = 0; start < tracked.length; start += 30) {
      final assets = await (await branchCollection('inventoryAssets'))
          .where('itemId', whereIn: tracked.skip(start).take(30).toList())
          .get();
      for (final asset in assets.docs) {
        final data = asset.data();
        if (data['status'] == 'retired' || data['status'] == 'disposed') {
          continue;
        }
        totals[data['itemId'] as String] = totals[data['itemId']]! + 1;
      }
    }
    return totals;
  }

  Future<InventoryItem?> item(String id) async {
    final document = await (await branchCollection('inventoryItems'))
        .doc(id)
        .get();
    return document.exists
        ? InventoryItem.fromMap(document.id, document.data()!)
        : null;
  }

  Future<List<InventoryVariant>> variants(String itemId) async =>
      (await _all('inventoryItems/$itemId/variants', InventoryVariant.fromMap))
        ..sort((left, right) => left.sku.compareTo(right.sku));

  // --- writes: masters are plain client CRUD (`firestore.rules`) ---

  Future<void> seedDefaults() => _seed(
    'inventoryCategories',
    defaultCategoryNames,
    noStore: 'Add a store before adding default categories.',
    fields: {'description': null, 'parentId': null},
  );

  Future<void> seedUnits() => _seed(
    'inventoryUnits',
    defaultUnitNames,
    noStore: 'Add a store before adding default units.',
  );

  /// Adds [names] to each store that has none yet (a store manager's own stores only). Safe to repeat.
  Future<void> _seed(
    String path,
    List<String> names, {
    required String noStore,
    Map<String, Object?> fields = const {},
  }) async {
    final targets = await stores();
    if (targets.isEmpty) writeFail(noStore);
    final collection = await branchCollection(path);
    final filled = {
      for (final document in (await collection.get()).docs)
        document.data()['storeId'],
    };
    // One batch per store keeps the rules' per-write document lookups within their limit.
    for (final store in targets) {
      if (filled.contains(store.id)) continue;
      final batch = FirebaseFirestore.instance.batch();
      for (final name in names) {
        batch.set(collection.doc(), {
          ...fields,
          'storeId': store.id,
          'name': name,
          'status': 'active',
          'createdBy': FirebaseAuth.instance.currentUser!.uid,
          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }
      await batch.commit();
    }
  }

  /// A top-level category in use cannot become a subcategory: its items and requests keep pointing to it,
  /// and without its own request/approve settings anyone could request and approve them.
  Future<void> saveCategory(Map<String, Object?> data) async {
    final id = data['id'] as String?;
    if (id != null && data['parentId'] != null) {
      final current = await (await branchCollection('inventoryCategories'))
          .doc(id)
          .get();
      if (current.data()?['parentId'] == null && await _inUseAsTopLevel(id)) {
        writeFail(
          'This category is used by items or requests, so it cannot be moved under another category.',
        );
      }
    }
    await saveMasterDocument('inventoryCategories', data);
  }

  Future<bool> _inUseAsTopLevel(String categoryId) async {
    final items = await branchCollection('inventoryItems');
    final requests = await branchCollection('inventoryIssueRequests');
    return await _any(items.where('categoryId', isEqualTo: categoryId)) ||
        await _any(requests.where('categoryId', isEqualTo: categoryId));
  }

  Future<void> setCategoryActive(String id, {required bool active}) =>
      setMasterActive('inventoryCategories', id, active: active);

  /// Units have no code: a new unit gets the Firestore auto ID and items store its name.
  /// A unit is never edited, so the name on an item always means what it did when the item was made.
  Future<void> saveUnit({required String storeId, required String name}) =>
      saveMasterDocument('inventoryUnits', {'storeId': storeId, 'name': name});

  /// Refused while an item of its store uses the unit.
  Future<void> deleteUnit(InventoryUnit unit) async {
    final items = await branchCollection('inventoryItems');
    if (await _any(
      items
          .where('storeId', isEqualTo: unit.storeId)
          .where('stockUnit', isEqualTo: unit.name),
    )) {
      writeFail(
        '"${unit.name}" is used by items, so it cannot be deleted. Delete those items or change their unit first.',
      );
    }
    await (await branchCollection('inventoryUnits')).doc(unit.id).delete();
  }

  /// Refused while the category has subcategories, items or issue requests.
  Future<void> deleteCategory(InventoryCategory category) async {
    final categories = await branchCollection('inventoryCategories');
    if (await _any(categories.where('parentId', isEqualTo: category.id))) {
      writeFail(
        '"${category.name}" has subcategories. Delete them before deleting it.',
      );
    }
    final items = await branchCollection('inventoryItems');
    if (await _inUseAsTopLevel(category.id) ||
        await _any(items.where('subcategoryId', isEqualTo: category.id))) {
      writeFail(
        '"${category.name}" is used by items or requests, so it cannot be deleted. Deactivate it instead.',
      );
    }
    await categories.doc(category.id).delete();
  }

  Future<bool> _any(Query<Map<String, dynamic>> query) async =>
      (await query.limit(1).get()).docs.isNotEmpty;

  Future<void> saveItem(Map<String, Object?> data) =>
      saveMasterDocument('inventoryItems', data, onCreate: {'imagePath': null});

  Future<void> setItemActive(String id, {required bool active}) =>
      setMasterActive('inventoryItems', id, active: active);

  Future<void> saveVariant(Map<String, Object?> data) {
    final fields = {...data};
    final itemId = fields.remove('itemId')! as String;
    return saveMasterDocument('inventoryItems/$itemId/variants', {
      ...fields,
      'itemId': itemId,
      if (fields['code'] != null) 'sku': fields['code'],
    });
  }

  /// Stores have no code: a new store gets the Firestore auto ID.
  Future<void> saveStore(Map<String, Object?> data) async {
    final fields = {...data};
    final id = fields.remove('id') as String?;
    final collection = await branchCollection('inventoryStores');
    final now = FieldValue.serverTimestamp();
    if (id != null) {
      await collection.doc(id).update({...fields, 'updatedAt': now});
      return;
    }
    await collection.add({
      'status': 'active',
      ...fields,
      'createdBy': FirebaseAuth.instance.currentUser!.uid,
      'createdAt': now,
      'updatedAt': now,
    });
  }

  Future<void> setStoreActive(String id, {required bool active}) =>
      setMasterActive('inventoryStores', id, active: active);
}
