import 'package:icue_ui/icue_ui.dart';
import 'package:inventory/src/ui/stock/shared/line_editor.dart';
import 'package:material_ui/material_ui.dart';

/// Stays at the bottom of Add stock: what is about to be added, and the button.
class ReceiveBar extends StatelessWidget {
  const ReceiveBar({
    required this.lines,
    required this.busy,
    required this.onSave,
    super.key,
  });

  final List<LineDraft> lines;
  final bool busy;
  final VoidCallback onSave;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: theme.colorScheme.surface,
      shape: Border(top: BorderSide(color: theme.colorScheme.outlineVariant)),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        // Not IcueCenteredBody: it takes all the height a bottom bar offers.
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: IcueBreakpoints.contentMaxWidth,
            ),
            child: Row(
              children: [
                Expanded(
                  child: ListenableBuilder(
                    listenable: Listenable.merge([
                      for (final line in lines) ...[line.quantity, line.cost],
                    ]),
                    builder: (context, _) {
                      var value = 0.0;
                      for (final line in lines) {
                        value +=
                            (double.tryParse(line.quantity.text.trim()) ?? 0) *
                            (double.tryParse(line.cost.text.trim()) ?? 0);
                      }
                      return Text(
                        [
                          switch (lines.length) {
                            0 => 'No items yet',
                            1 => '1 item',
                            final count => '$count items',
                          },
                          if (value > 0) 'Value ${value.toRupees()}',
                        ].join(' · '),
                        style: theme.textTheme.titleSmall,
                      );
                    },
                  ),
                ),
                const SizedBox(width: 12),
                IcueButton(
                  label: busy ? 'Adding…' : 'Add to stock',
                  onPressed: busy ? null : onSave,
                  leadingIcon: Icons.check_circle_outline_rounded,
                  isLoading: busy,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
