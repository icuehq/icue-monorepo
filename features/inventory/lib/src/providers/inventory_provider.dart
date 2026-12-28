import 'package:icue_firebase/icue_firebase.dart';
import 'package:injectable/injectable.dart';
import 'package:inventory/src/models/inventory_masters.dart';
import 'package:inventory/src/services/inventory_service.dart';

@lazySingleton
class InventoryProvider extends LoadingProvider {
  InventoryProvider(this._service);

  /// A separate item list for the item picker, so its search and store never change the Items page.
  /// It loads no stock figures.
  InventoryProvider pickerList() =>
      InventoryProvider(_service).._withStock = false;

  final InventoryService _service;
  bool _withStock = true;

  List<InventoryCategory> categories = [];
  List<InventoryUnit> units = [];
  List<InventoryStore> stores = [];

  // Item list (paged).
  final List<InventoryItem> items = [];
  bool itemsLoading = false;
  bool hasMoreItems = false;
  String itemSearch = '';
  String? itemCategoryId;

  /// How many of each loaded item are in stock (by item ID); missing until loaded.
  final Map<String, double> inStock = {};

  /// Restricts the loaded items to one store (set per load).
  String? itemStoreId;
  DocumentSnapshot<Map<String, dynamic>>? _cursor;
  int _searchOffset = 0;

  /// Bumped by every load and [clearSession], so a slower earlier page is dropped.
  int _itemsLoad = 0;

  /// Forgets everything loaded for the previous user or branch (sign-out or branch change).
  void clearSession() {
    _itemsLoad++;
    _service.clearCache();
    categories = [];
    units = [];
    stores = [];
    items.clear();
    itemsLoading = false;
    hasMoreItems = false;
    itemSearch = '';
    itemCategoryId = null;
    inStock.clear();
    itemStoreId = null;
    _cursor = null;
    _searchOffset = 0;
    errorMessage = null;
    notifyListeners();
  }

  InventoryCategory? category(String? id) {
    for (final category in categories) {
      if (category.id == id) return category;
    }
    return null;
  }

  String? _scopedUserId;

  /// Restricts the module to the stores assigned to [userId] (a store manager); set by the app on every sign-in.
  void scopeTo({required String? userId, required bool restricted}) {
    if (userId == _scopedUserId && restricted == _service.restricted) return;
    _scopedUserId = userId;
    _service.scopeTo(userId: userId, restricted: restricted);
    categories = [];
    units = [];
    stores = [];
    items.clear();
    notifyListeners();
  }

  /// A store manager never sees "All stores": the lists are always of their assigned stores.
  bool get restricted => _service.restricted;

  /// The Store filter is pointless with a single store.
  bool get showStoreFilter => stores.length > 1;

  /// The store's name, or `null` when the store is unknown.
  String? storeName(String? id) {
    for (final store in stores) {
      if (store.id == id) return store.name;
    }
    return null;
  }

  List<InventoryCategory> get topCategories =>
      categories.where((category) => category.parentId == null).toList();

  List<InventoryCategory> topCategoriesForStore(String? storeId) => categories
      .where(
        (category) =>
            category.parentId == null &&
            (storeId == null || category.storeId == storeId),
      )
      .toList();

  /// Loads the user's permissions and the small master lists.
  Future<void> loadMasters() => load(() async {
    final masterLists = await Future.wait([
      _service.categories(),
      _service.units(),
      _service.stores(),
    ]);
    categories = masterLists[0] as List<InventoryCategory>;
    units = masterLists[1] as List<InventoryUnit>;
    stores = masterLists[2] as List<InventoryStore>;
  });

  /// (Re)loads the first page, or the next one when [more] is true.
  Future<void> loadItems({
    bool more = false,
    String? search,
    String? categoryId,
    bool clearCategory = false,
    String? storeId,
    bool clearStore = false,
  }) async {
    if (more && (itemsLoading || !hasMoreItems)) return;
    if (!more) {
      itemSearch = search ?? itemSearch;
      itemCategoryId = clearCategory ? null : (categoryId ?? itemCategoryId);
      itemStoreId = clearStore ? null : (storeId ?? itemStoreId);
      if (itemCategoryId != null && itemStoreId != null) {
        final currentCategory = category(itemCategoryId!);
        if (currentCategory != null && currentCategory.storeId != itemStoreId) {
          itemCategoryId = null;
        }
      }
      _cursor = null;
      _searchOffset = 0;
    }
    itemsLoading = true;
    errorMessage = null;
    notifyListeners();
    final load = ++_itemsLoad;
    try {
      final query = itemSearch.trim();
      if (query.isEmpty) {
        final page = await _service.items(
          categoryId: itemCategoryId,
          storeId: itemStoreId,
          after: _cursor,
        );
        if (load != _itemsLoad) return;
        if (!more) items.clear();
        items.addAll(page.items);
        _cursor = page.cursor;
        hasMoreItems = page.hasMore;
      } else {
        final page = await _service.searchItems(
          query,
          categoryId: itemCategoryId,
          storeId: itemStoreId,
          offset: _searchOffset,
        );
        if (load != _itemsLoad) return;
        if (!more) items.clear();
        items.addAll(
          page.items.where(
            (item) => itemStoreId == null || item.storeId == itemStoreId,
          ),
        );
        _searchOffset += page.items.length;
        hasMoreItems = page.hasMore;
      }
      if (_withStock) await _loadInStock(load, again: !more);
    } catch (error) {
      if (load == _itemsLoad) errorMessage = callableErrorMessage(error);
    } finally {
      if (load == _itemsLoad) itemsLoading = false;
      notifyListeners();
    }
  }

  /// Stock figures for the loaded items: all of them [again] with a first page, else only the missing ones.
  /// The list works without them if this fails.
  Future<void> _loadInStock(int load, {required bool again}) async {
    final wanted = [
      for (final item in items)
        if (again || !inStock.containsKey(item.id)) item,
    ];
    if (wanted.isEmpty) return;
    try {
      final figures = await _service.inStock(wanted);
      if (load == _itemsLoad) inStock.addAll(figures);
    } catch (error, stack) {
      logError(error, stack, 'Loading stock figures');
      // Shown as "—" rather than as an old figure.
      if (load == _itemsLoad) {
        for (final item in wanted) {
          inStock.remove(item.id);
        }
      }
    }
  }

  Future<InventoryItem?> item(String id) => _service.item(id);

  /// Refreshes the in-stock figure of one item (shown as "—" if it can't be read).
  Future<void> loadStockOf(InventoryItem item) async {
    try {
      inStock.addAll(await _service.inStock([item]));
      notifyListeners();
    } catch (error, stack) {
      logError(error, stack, 'Loading stock figure');
    }
  }

  Future<List<InventoryVariant>> variants(String itemId) =>
      _service.variants(itemId);

  // Writes return true on success, else set [errorMessage].

  Future<bool> seedDefaults() =>
      _write(_service.seedDefaults, reload: loadMasters);

  Future<bool> seedUnits() => _write(_service.seedUnits, reload: loadMasters);

  Future<bool> saveCategory(Map<String, Object?> data) =>
      _write(() => _service.saveCategory(data), reload: loadMasters);

  Future<bool> setCategoryActive(String id, {required bool active}) => _write(
    () => _service.setCategoryActive(id, active: active),
    reload: loadMasters,
  );

  Future<bool> saveUnit({required String storeId, required String name}) =>
      _write(
        () => _service.saveUnit(storeId: storeId, name: name),
        reload: loadMasters,
      );

  Future<bool> deleteUnit(InventoryUnit unit) =>
      _write(() => _service.deleteUnit(unit), reload: loadMasters);

  Future<bool> deleteCategory(InventoryCategory category) =>
      _write(() => _service.deleteCategory(category), reload: loadMasters);

  Future<bool> saveItem(Map<String, Object?> data) =>
      _write(() => _service.saveItem(data), reload: loadItems);

  Future<bool> setItemActive(String id, {required bool active}) => _write(
    () => _service.setItemActive(id, active: active),
    reload: loadItems,
  );

  Future<bool> saveVariant(Map<String, Object?> data) =>
      _write(() => _service.saveVariant(data));

  Future<bool> saveStore(Map<String, Object?> data) =>
      _write(() => _service.saveStore(data), reload: loadMasters);

  Future<bool> setStoreActive(String id, {required bool active}) => _write(
    () => _service.setStoreActive(id, active: active),
    reload: loadMasters,
  );

  Future<bool> _write(
    Future<void> Function() call, {
    Future<void> Function()? reload,
  }) async {
    errorMessage = null;
    try {
      await call();
    } catch (error) {
      errorMessage = callableErrorMessage(error);
      notifyListeners();
      return false;
    }
    await reload?.call();
    return true;
  }
}
