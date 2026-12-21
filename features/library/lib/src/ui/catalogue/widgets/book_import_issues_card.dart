import 'package:icue_ui/icue_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_library/src/import/book_import.dart';
import 'package:school_library/src/ui/catalogue/widgets/book_import_problem_group.dart';

/// The sheet's rows that cannot be imported, one section per problem, each fixable in place.
class BookImportIssuesCard extends StatelessWidget {
  const BookImportIssuesCard({
    required this.plan,
    required this.onFix,
    required this.onDownload,
    super.key,
  });

  final BookImportPlan plan;

  /// New values for cells: row, template column key, value.
  final void Function(List<(int, String, String)> cells) onFix;

  /// Downloads every problem as a sheet the user can work through.
  final VoidCallback onDownload;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final rowCount = plan.issues.length;
    final groups = plan.problemGroups;

    final download = IcueButton(
      label: 'Download list',
      leadingIcon: Icons.download_rounded,
      variant: IcueButtonVariant.outline,
      size: IcueButtonSize.small,
      onPressed: onDownload,
    );
    final heading = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '$rowCount ${rowCount == 1 ? 'row needs' : 'rows need'} a fix before importing',
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Fix them right here: change a value and press Enter or Save. '
          'Your spreadsheet file is not changed. '
          'Prefer Excel? Download the list, fix the file and upload it again.',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: scheme.onSurfaceVariant,
          ),
        ),
      ],
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: scheme.error.withValues(alpha: 0.05),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: scheme.error.withValues(alpha: 0.25)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: scheme.error.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      Icons.build_circle_outlined,
                      color: scheme.error,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(child: heading),
                  if (context.isWide) ...[const SizedBox(width: 12), download],
                ],
              ),
              if (!context.isWide) ...[
                const SizedBox(height: 10),
                Align(alignment: Alignment.centerLeft, child: download),
              ],
            ],
          ),
        ),
        for (final group in groups) ...[
          const SizedBox(height: 14),
          BookImportProblemSection(
            key: ValueKey(group.problem),
            group: group,
            onFix: onFix,
          ),
        ],
      ],
    );
  }
}
