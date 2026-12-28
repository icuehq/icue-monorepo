import 'package:auth/auth.dart';
import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';
import 'package:icue_ui/icue_ui.dart';
import 'package:inventory/inventory.dart';
import 'package:inventory/src/ui/routing/inventory_destinations.dart';
import 'package:inventory/src/ui/routing/inventory_pages.dart'
    deferred as pages;
import 'package:inventory/src/ui/shared/widgets/record_loader.dart';
import 'package:inventory/src/ui/widgets/no_store_assigned_gate.dart';
import 'package:inventory/src/ui/widgets/store_manager_logout_button.dart';
import 'package:provider/provider.dart';

Widget _inventoryPage(WidgetBuilder builder) =>
    IcueDeferred(load: pages.loadLibrary, builder: builder);

/// The report named in the URL; null when it is missing or unknown.
InventoryReport? _report(GoRouterState state) =>
    InventoryReport.values.asNameMap()[state.uri.queryParameters['name']];

/// Inventory screens as go_router routes, inside a shell that adds side navigation on wide screens.
List<RouteBase> inventoryRoutes() => [
  ShellRoute(
    builder: (context, state, child) {
      final storeManager = context.read<AuthProvider>().isAssignedStoresOnly;
      return NoStoreAssignedGate(
        child: IcueModuleShell(
          title: 'Inventory',
          subtitle: context.select<AuthProvider, String?>(
            (auth) => auth.schoolName,
          ),
          homePath: InventoryRoutes.inventory,
          // Store managers live in this module; there is no dashboard to go back to.
          exitPath: storeManager ? null : '/',
          location: state.uri.path,
          footer: const StoreManagerLogoutButton(expanded: true),
          destinations: [
            for (final entry in inventoryEntries()) entry.destination,
          ],
          child: child,
        ),
      );
    },
    routes: _inventoryPages,
  ),
  GoRoute(
    path: InventoryRoutes.inventoryApproval,
    builder: (context, state) => _inventoryPage(
      (_) => pages.IssueRequestPage(
        requestId: state.uri.queryParameters['id'] ?? '',
        approvalOnly: true,
      ),
    ),
  ),
];

final _inventoryPages = <RouteBase>[
  GoRoute(
    path: InventoryRoutes.inventory,
    name: InventoryRoutes.inventoryName,
    builder: (context, state) =>
        _inventoryPage((_) => pages.InventoryLanding()),
  ),
  GoRoute(
    path: InventoryRoutes.inventoryCategories,
    name: InventoryRoutes.inventoryCategoriesName,
    builder: (context, state) => _inventoryPage((_) => pages.CategoriesPage()),
  ),
  GoRoute(
    path: InventoryRoutes.inventoryUnits,
    name: InventoryRoutes.inventoryUnitsName,
    builder: (context, state) => _inventoryPage((_) => pages.UnitsPage()),
  ),
  GoRoute(
    path: InventoryRoutes.inventoryStores,
    name: InventoryRoutes.inventoryStoresName,
    builder: (context, state) => _inventoryPage((_) => pages.StoresPage()),
  ),
  GoRoute(
    path: InventoryRoutes.inventoryItems,
    name: InventoryRoutes.inventoryItemsName,
    builder: (context, state) => _inventoryPage(
      (_) => pages.ItemsPage(categoryId: state.uri.queryParameters['category']),
    ),
  ),
  GoRoute(
    path: InventoryRoutes.inventoryItemForm,
    name: InventoryRoutes.inventoryItemFormName,
    builder: (context, state) => _inventoryPage((_) {
      final id = state.uri.queryParameters['id'];
      if (id == null) return pages.ItemFormPage();
      return RecordLoader<InventoryItem>(
        key: ValueKey(id),
        title: 'Edit item',
        load: (context) => context.read<InventoryProvider>().item(id),
        builder: (item) => pages.ItemFormPage(item: item),
      );
    }),
  ),
  GoRoute(
    path: InventoryRoutes.inventoryItemDetails,
    name: InventoryRoutes.inventoryItemDetailsName,
    builder: (context, state) => _inventoryPage(
      (_) =>
          pages.ItemDetailsPage(itemId: state.uri.queryParameters['id'] ?? ''),
    ),
  ),
  GoRoute(
    path: InventoryRoutes.inventoryStock,
    name: InventoryRoutes.inventoryStockName,
    builder: (context, state) => _inventoryPage((_) => pages.StockPage()),
  ),
  GoRoute(
    path: InventoryRoutes.inventoryStockDetails,
    name: InventoryRoutes.inventoryStockDetailsName,
    builder: (context, state) {
      final id = state.uri.queryParameters['id'] ?? '';
      return _inventoryPage(
        (_) => RecordLoader<InventoryBalance>(
          key: ValueKey(id),
          title: 'Stock details',
          load: (context) => context.read<StockProvider>().balance(id),
          builder: (balance) => pages.StockDetailsPage(balance: balance),
        ),
      );
    },
  ),
  GoRoute(
    path: InventoryRoutes.inventoryReceive,
    name: InventoryRoutes.inventoryReceiveName,
    builder: (context, state) => _inventoryPage(
      (_) => pages.ReceivePage(
        storeId: state.uri.queryParameters['store'],
        itemId: state.uri.queryParameters['item'],
      ),
    ),
  ),
  GoRoute(
    path: InventoryRoutes.inventoryRequests,
    name: InventoryRoutes.inventoryRequestsName,
    builder: (context, state) =>
        _inventoryPage((_) => pages.IssueRequestsPage()),
  ),
  GoRoute(
    path: InventoryRoutes.inventoryRequestDetail,
    name: InventoryRoutes.inventoryRequestDetailName,
    builder: (context, state) => _inventoryPage(
      (_) => pages.IssueRequestPage(
        requestId: state.uri.queryParameters['id'] ?? '',
      ),
    ),
  ),
  GoRoute(
    path: InventoryRoutes.inventoryIssueReturn,
    name: InventoryRoutes.inventoryIssueReturnName,
    builder: (context, state) {
      final id = state.uri.queryParameters['id'] ?? '';
      return _inventoryPage(
        (_) => RecordLoader<InventoryIssue>(
          key: ValueKey(id),
          title: 'Return',
          load: (context) => context.read<StockProvider>().issue(id),
          builder: (issue) => pages.IssueReturnPage(issue: issue),
        ),
      );
    },
  ),
  GoRoute(
    path: InventoryRoutes.inventoryPurchaseRequests,
    name: InventoryRoutes.inventoryPurchaseRequestsName,
    builder: (context, state) =>
        _inventoryPage((_) => pages.PurchaseRequestsPage()),
  ),
  GoRoute(
    path: InventoryRoutes.inventoryPurchaseRequestForm,
    name: InventoryRoutes.inventoryPurchaseRequestFormName,
    builder: (context, state) => _inventoryPage((_) {
      final id = state.uri.queryParameters['id'];
      if (id == null) return pages.PurchaseRequestFormPage();
      return RecordLoader<InventoryPurchaseRequest>(
        key: ValueKey(id),
        title: 'Edit purchase request',
        load: (context) => context.read<ProcurementProvider>().loadRequest(id),
        builder: (request) => pages.PurchaseRequestFormPage(existing: request),
      );
    }),
  ),
  GoRoute(
    path: InventoryRoutes.inventoryPurchaseRequestDetail,
    name: InventoryRoutes.inventoryPurchaseRequestDetailName,
    builder: (context, state) => _inventoryPage(
      (_) => pages.PurchaseRequestPage(
        requestId: state.uri.queryParameters['id'] ?? '',
      ),
    ),
  ),
  GoRoute(
    path: InventoryRoutes.inventoryAssets,
    name: InventoryRoutes.inventoryAssetsName,
    builder: (context, state) => _inventoryPage((_) => pages.AssetsPage()),
  ),
  GoRoute(
    path: InventoryRoutes.inventoryAssetDetails,
    name: InventoryRoutes.inventoryAssetDetailsName,
    builder: (context, state) => _inventoryPage(
      (_) => pages.AssetDetailsPage(
        assetId: state.uri.queryParameters['id'] ?? '',
      ),
    ),
  ),
  GoRoute(
    path: InventoryRoutes.inventoryAssetForm,
    name: InventoryRoutes.inventoryAssetFormName,
    builder: (context, state) => _inventoryPage(
      (_) =>
          pages.AssetFormPage(assetId: state.uri.queryParameters['id'] ?? ''),
    ),
  ),
  GoRoute(
    path: InventoryRoutes.inventoryMaintenance,
    name: InventoryRoutes.inventoryMaintenanceName,
    builder: (context, state) => _inventoryPage((_) => pages.MaintenancePage()),
  ),
  GoRoute(
    path: InventoryRoutes.inventoryReports,
    name: InventoryRoutes.inventoryReportsName,
    builder: (context, state) =>
        _inventoryPage((_) => pages.InventoryReportsPage()),
  ),
  GoRoute(
    path: InventoryRoutes.inventoryReport,
    name: InventoryRoutes.inventoryReportName,
    redirect: (context, state) =>
        _report(state) == null ? InventoryRoutes.inventoryReports : null,
    builder: (context, state) => _inventoryPage(
      (_) => pages.InventoryReportPage(report: _report(state)!),
    ),
  ),
  GoRoute(
    path: InventoryRoutes.inventoryUnavailable,
    name: InventoryRoutes.inventoryUnavailableName,
    builder: (context, state) => _inventoryPage((_) => pages.UnavailablePage()),
  ),
  GoRoute(
    path: InventoryRoutes.inventoryUnavailableResolve,
    name: InventoryRoutes.inventoryUnavailableResolveName,
    builder: (context, state) {
      final id = state.uri.queryParameters['id'] ?? '';
      return _inventoryPage(
        (_) => RecordLoader<InventoryUnavailable>(
          key: ValueKey(id),
          title: 'Resolve Stock',
          load: (context) => context.read<StockProvider>().unavailable(id),
          builder: (record) => pages.UnavailableResolvePage(record: record),
        ),
      );
    },
  ),
];
