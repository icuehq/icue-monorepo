import 'package:icue_ui/icue_ui.dart';
import 'package:icueadmin/features/request_item/models/request_item_line.dart';
import 'package:icueadmin/features/request_item/widgets/request_summary_panel.dart';
import 'package:material_ui/material_ui.dart';

/// Phone step after the catalog: check the items, say why, send.
class RequestReviewPage extends StatefulWidget {
  const RequestReviewPage({
    required this.lines,
    required this.purposeController,
    required this.storeName,
    required this.isSubmitting,
    required this.onSubmit,
    required this.onRemoveLine,
    required this.onClearAll,
    super.key,
  });

  /// Owned by the catalog; this page rebuilds itself after changing it.
  final List<RequestItemLine> lines;
  final TextEditingController purposeController;
  final String Function(String storeId) storeName;
  final bool Function() isSubmitting;

  /// True once every request was sent.
  final Future<bool> Function() onSubmit;
  final void Function(RequestItemLine line) onRemoveLine;
  final VoidCallback onClearAll;

  @override
  State<RequestReviewPage> createState() => _RequestReviewPageState();
}

class _RequestReviewPageState extends State<RequestReviewPage> {
  Future<void> _submit() async {
    final sending = widget.onSubmit();
    setState(() {});
    final sent = await sending;
    if (!mounted) return;
    if (sent) {
      Navigator.of(context).pop();
    } else {
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Your request'),
      actions: [
        IconButton(
          tooltip: 'Clear all items',
          icon: const Icon(Icons.delete_sweep_outlined),
          onPressed: widget.isSubmitting()
              ? null
              : () {
                  widget.onClearAll();
                  Navigator.of(context).pop();
                },
        ),
      ],
    ),
    body: IcueCenteredBody(
      maxWidth: IcueBreakpoints.formMaxWidth,
      child: RequestSummaryPanel(
        fullPage: true,
        lines: widget.lines,
        purposeController: widget.purposeController,
        storeName: widget.storeName,
        isSubmitting: widget.isSubmitting(),
        onSubmit: _submit,
        onRemoveLine: (line) {
          setState(() => widget.onRemoveLine(line));
          if (widget.lines.isEmpty) Navigator.of(context).pop();
        },
        onClearAll: widget.onClearAll,
      ),
    ),
  );
}
