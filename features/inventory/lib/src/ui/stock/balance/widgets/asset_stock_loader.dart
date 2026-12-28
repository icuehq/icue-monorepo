import 'package:inventory/inventory.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Draws nothing: loads the asset rows of the Stock list, again when [storeId]
/// changes or it is rebuilt with a new key.
class AssetStockLoader extends StatefulWidget {
  const AssetStockLoader({this.storeId, super.key});

  final String? storeId;

  @override
  State<AssetStockLoader> createState() => _AssetStockLoaderState();
}

class _AssetStockLoaderState extends State<AssetStockLoader> {
  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(AssetStockLoader oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.storeId != widget.storeId) _load();
  }

  void _load() => WidgetsBinding.instance.addPostFrameCallback((_) async {
    if (!mounted) return;
    final assets = context.read<AssetsProvider>();
    final stock = context.read<StockProvider>();
    await assets.loadAssetStock(widget.storeId);
    await stock.loadItemNames(assets.assetStock.map((row) => row.itemId));
  });

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
