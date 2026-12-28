import 'package:icue_firebase/icue_firebase.dart';
import 'package:icue_ui/icue_ui.dart';
import 'package:inventory/inventory.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Loads the record a page was opened with (its ID is in the URL, so a browser refresh works), and the
/// masters, before building the page. Give it the record's ID as key.
class RecordLoader<T extends Object> extends StatefulWidget {
  const RecordLoader({
    required this.title,
    required this.load,
    required this.builder,
    super.key,
  });

  /// The app bar title while loading, and when there is nothing to show.
  final String title;

  /// Null when the record does not exist; throws when it cannot be read.
  final Future<T?> Function(BuildContext context) load;
  final Widget Function(T record) builder;

  @override
  State<RecordLoader<T>> createState() => _RecordLoaderState<T>();
}

class _RecordLoaderState<T extends Object> extends State<RecordLoader<T>> {
  T? _record;
  String? _error;
  var _loading = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    if (!mounted) return;
    setState(() => _loading = true);
    T? record;
    String? error;
    try {
      final inventoryProvider = context.read<InventoryProvider>();
      if (inventoryProvider.stores.isEmpty) {
        await inventoryProvider.loadMasters();
      }
      if (!mounted) return;
      // Forms need the stores, categories and units for their dropdowns.
      if (inventoryProvider.stores.isEmpty) {
        error = inventoryProvider.errorMessage;
      }
      if (error == null) record = await widget.load(context);
    } catch (exception, stack) {
      logError(exception, stack, 'Loading ${widget.title}');
      error = callableErrorMessage(exception);
    }
    if (!mounted) return;
    setState(() {
      _record = record;
      _error = error;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final record = _record;
    if (record != null) return widget.builder(record);
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : IcueEmptyState.error(
              title: _error == null ? 'Not found' : 'Something went wrong',
              message: _error ?? 'This record is no longer available. Go back and refresh the list.',
              onAction: _load,
            ),
    );
  }
}
