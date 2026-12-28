import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:icue_firebase/icue_firebase.dart';
import 'package:inventory/inventory.dart';
import 'package:inventory/src/providers/list_state.dart';

InventoryItem _item(String id) =>
    InventoryItem.fromMap(id, {'name': id, 'storeId': 's'});

/// Item searches answer when the test says so.
class _Items extends InventoryService {
  final answers =
      <String, Completer<({List<InventoryItem> items, bool hasMore})>>{};

  @override
  Future<({List<InventoryItem> items, bool hasMore})> searchItems(
    String query, {
    String? categoryId,
    String? storeId,
    int offset = 0,
    int limit = 25,
  }) => (answers[query] = Completer()).future;

  /// The stock figure of every item; null fails.
  double? figure = 1;
  int figureReads = 0;

  @override
  Future<Map<String, double>> inStock(Iterable<InventoryItem> items) async {
    figureReads++;
    final value = figure ?? (throw StateError('offline'));
    return {for (final item in items) item.id: value};
  }
}

class _Stock extends StockService {
  _Stock() : super(InventoryService());

  final answers =
      <String, Completer<({List<InventoryBalance> balances, bool hasMore})>>{};
  final offsets = <int>[];

  @override
  Future<({List<InventoryBalance> balances, bool hasMore})> searchBalances(
    String query, {
    InventoryStore? store,
    bool lowOnly = false,
    int offset = 0,
    int limit = 50,
  }) {
    offsets.add(offset);
    return (answers[query] = Completer()).future;
  }

  @override
  Future<Map<String, InventoryItem>> itemsByIds(Iterable<String> ids) async =>
      {};
}

// ignore: subtype_of_sealed_class, a stand-in that is never run
/// Any use of it fails: a query the list must not run.
class _UnusedQuery extends Fake implements Query<Map<String, dynamic>> {}

void main() {
  setUpAll(TestWidgetsFlutterBinding.ensureInitialized);

  test('items: a search typed while another loads wins', () async {
    final service = _Items();
    final provider = InventoryProvider(service);
    final first = provider.loadItems(search: 'p');
    final second = provider.loadItems(search: 'pen');
    service.answers['pen']!.complete((items: [_item('pen')], hasMore: false));
    await second;
    service.answers['p']!.complete((items: [_item('paper')], hasMore: true));
    await first;
    expect(provider.items.map((item) => item.id), ['pen']);
    expect(provider.hasMoreItems, isFalse);
    expect(provider.itemsLoading, isFalse);
  });

  test('items: "Load more" waits for the page being loaded', () async {
    final service = _Items();
    final provider = InventoryProvider(service)..hasMoreItems = true;
    final load = provider.loadItems(search: 'pen');
    await provider.loadItems(more: true);
    service.answers['pen']!.complete((items: [_item('pen')], hasMore: false));
    await load;
    expect(provider.items, hasLength(1));
  });

  test('items: a reload reads the stock figures again', () async {
    final service = _Items();
    final provider = InventoryProvider(service);
    Future<void> load() async {
      final loading = provider.loadItems(search: 'pen');
      service.answers['pen']!.complete((items: [_item('pen')], hasMore: false));
      await loading;
    }

    await load();
    expect(provider.inStock['pen'], 1);
    service.figure = 5;
    await load();
    expect(provider.inStock['pen'], 5);
    service.figure = null; // unknown is shown, not the old figure
    await load();
    expect(provider.inStock['pen'], isNull);
    expect(provider.items, hasLength(1));
  });

  test(
    'items: the picker leaves the Items page and its filters alone',
    () async {
      final service = _Items();
      final provider = InventoryProvider(service);
      final page = provider.loadItems(search: 'pen');
      service.answers['pen']!.complete((items: [_item('pen')], hasMore: false));
      await page;
      final reads = service.figureReads;
      final picker = provider.pickerList();
      final picking = picker.loadItems(search: 'ink', storeId: 's');
      service.answers['ink']!.complete((items: [_item('ink')], hasMore: false));
      await picking;
      expect(picker.items.single.id, 'ink');
      expect(provider.items.single.id, 'pen');
      expect(provider.itemStoreId, isNull);
      expect(provider.itemSearch, 'pen');
      expect(service.figureReads, reads); // the picker shows no figures
    },
  );

  test('balances: a late reply does not move the paging position', () async {
    final service = _Stock();
    final provider = StockProvider(service);
    InventoryBalance balance(String id) =>
        InventoryBalance.fromMap(id, {'itemId': id, 'storeId': 's'});
    final first = provider.loadBalances(null, search: 'p');
    final second = provider.loadBalances(null, search: 'pen');
    service.answers['pen']!.complete((
      balances: [balance('pen')],
      hasMore: true,
    ));
    await second;
    service.answers['p']!.complete((
      balances: [balance('a'), balance('b')],
      hasMore: false,
    ));
    await first;
    expect(provider.balances.map((row) => row.id), ['pen']);
    expect(provider.hasMoreBalances, isTrue);
    final more = provider.loadMoreBalances();
    service.answers['pen']!.complete((
      balances: <InventoryBalance>[],
      hasMore: false,
    ));
    await more;
    expect(service.offsets.last, 1);
  });

  group('ListState', () {
    ListState<int> state(Future<ListQuery> Function(String? status) query) =>
        ListState<int>(
          query: (status, _) => query(status),
          fromDocument: (_) => 0,
          onChange: () {},
        );

    test(
      'a query that cannot be built shows an error that can be retried',
      () async {
        var tries = 0;
        final list = state((_) {
          tries++;
          return Future.error(StateError('offline'));
        });
        await list.load();
        expect(list.pager.error, isA<StateError>());
        expect(list.pager.loading, isFalse);
        await list.pager.retry();
        expect(tries, 2);
      },
    );

    test('an older filter answering late is dropped', () async {
      final slow = Completer<ListQuery>();
      final list = state(
        (status) => status == null
            ? slow.future
            : Future.error(StateError('newest filter')),
      );
      final first = list.load();
      await list.setStatus('open');
      slow.complete(_UnusedQuery());
      await first; // would throw if the late query ran
      expect(list.pager.error, isA<StateError>());
    });
  });
}
