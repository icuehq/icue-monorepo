import 'package:icue_ui/icue_ui.dart';
import 'package:inventory/inventory.dart';
import 'package:inventory/src/ui/assets/shared/asset_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Picks one available unit of [line]'s item and assigns it to the person who made [request], which counts
/// it as issued there. True when it was assigned.
Future<bool> assignRequestedAsset(
  BuildContext context,
  InventoryIssueRequest request,
  RequestLine line,
) async {
  final personErpId = int.tryParse(request.createdBy);
  if (personErpId == null) {
    showMessage(context, 'Could not find the person who made this request.');
    return false;
  }
  final asset = await IcueDialog.show<InventoryAsset>(
    context,
    title: 'Choose a unit to assign',
    description: context.read<StockProvider>().itemName(line.itemId),
    content: _AvailableAssets(storeId: request.storeId, itemId: line.itemId),
    primaryAction: IcueDialogAction(
      label: 'Cancel',
      variant: IcueButtonVariant.ghost,
      onPressed: () => Navigator.of(context, rootNavigator: true).pop(),
    ),
  );
  if (asset == null || !context.mounted) return false;
  return assetSubmit(
    context,
    (assetsProvider) => assetsProvider.act('inventory-asset-assign', {
      'id': asset.id,
      'assignee': {'type': 'staff', 'personErpId': personErpId},
      'issueRequestId': request.id,
    }),
    close: false,
    done: '${asset.code} assigned',
  );
}

class _AvailableAssets extends StatefulWidget {
  const _AvailableAssets({required this.storeId, required this.itemId});

  final String storeId;
  final String itemId;

  @override
  State<_AvailableAssets> createState() => _AvailableAssetsState();
}

class _AvailableAssetsState extends State<_AvailableAssets> {
  late final _assets = context.read<AssetsProvider>().availableAssets(
    storeId: widget.storeId,
    itemId: widget.itemId,
  );

  @override
  Widget build(BuildContext context) => FutureBuilder<List<InventoryAsset>?>(
    future: _assets,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return const Padding(
          padding: EdgeInsets.all(24),
          child: Center(child: CircularProgressIndicator()),
        );
      }
      final assets = snapshot.data;
      if (assets == null) {
        return Text(
          context.read<AssetsProvider>().errorMessage ??
              'Could not load the assets',
        );
      }
      if (assets.isEmpty) {
        return const Text(
          'No registered unit is available in this store. Received units must be registered in Asset management first.',
        );
      }
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final asset in assets)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(asset.code),
              subtitle: Text(
                [
                  asset.name,
                  if (asset.serialNumber != null) 'SN ${asset.serialNumber}',
                  humanizeStatus(asset.condition),
                ].join(' · '),
              ),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () =>
                  Navigator.of(context, rootNavigator: true).pop(asset),
            ),
        ],
      );
    },
  );
}
