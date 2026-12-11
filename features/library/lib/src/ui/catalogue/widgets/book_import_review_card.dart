import 'package:icue_ui/icue_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_library/school_library.dart';
import 'package:school_library/src/import/book_import.dart';
import 'package:school_library/src/ui/catalogue/widgets/book_import_changes_bar.dart';
import 'package:school_library/src/ui/catalogue/widgets/book_import_duplicates_card.dart';
import 'package:school_library/src/ui/catalogue/widgets/book_import_existing_notice.dart';
import 'package:school_library/src/ui/catalogue/widgets/book_import_issues_card.dart';
import 'package:school_library/src/ui/catalogue/widgets/book_import_match_card.dart';
import 'package:school_library/src/ui/catalogue/widgets/book_import_preview_section.dart';
import 'package:school_library/src/ui/catalogue/widgets/book_import_summary_cards.dart';

/// Step 3 of the book import: the summary, then whatever the user still has to decide or fix
/// (look-alike books, column and value matches, row problems), then the preview and import.
class BookImportReviewCard extends StatelessWidget {
  const BookImportReviewCard({
    required this.plan,
    required this.results,
    required this.isImporting,
    required this.isFinished,
    required this.failedCount,
    required this.copiesAdded,
    required this.changedCount,
    required this.onUndo,
    required this.onMerge,
    required this.onKeepApart,
    required this.onColumn,
    required this.onValue,
    required this.onCreateCategory,
    required this.onFix,
    required this.onDownload,
    required this.onImport,
    required this.onReset,
    super.key,
  });

  final BookImportPlan plan;
  final Map<int, BookImportResult> results;
  final bool isImporting;
  final bool isFinished;
  final int failedCount;
  final int copiesAdded;

  /// Values changed and look-alike groups kept apart on this page.
  final int changedCount;
  final VoidCallback onUndo;
  final void Function(List<(int, String, String)> cells, List<String> keptApart)
  onMerge;
  final void Function(List<String> keys) onKeepApart;
  final void Function(String header, String key) onColumn;
  final void Function(String column, String sheetValue, String option) onValue;
  final void Function(String name) onCreateCategory;
  final void Function(List<(int, String, String)> cells) onFix;
  final VoidCallback onDownload;
  final VoidCallback onImport;
  final VoidCallback onReset;

  @override
  Widget build(BuildContext context) => IcueFormSectionCard(
    title: '3. Review and import',
    icon: Icons.fact_check_outlined,
    children: [
      BookImportSummaryCards(
        plan: plan,
        resultsCount: results.length,
        failedCount: failedCount,
        isFinished: isFinished,
        isImporting: isImporting,
      ),
      const SizedBox(height: 16),
      if (changedCount > 0) ...[
        BookImportChangesBar(changedCount: changedCount, onUndo: onUndo),
        const SizedBox(height: 16),
      ],
      if (plan.values.isNotEmpty ||
          plan.unknownAuthorLines.isNotEmpty ||
          plan.columnProblems.isNotEmpty ||
          plan.columns.any((column) => !column.isExact)) ...[
        BookImportMatchCard(
          plan: plan,
          enabled: !isImporting && !isFinished,
          onColumn: onColumn,
          onValue: onValue,
          onCreateCategory: onCreateCategory,
        ),
        const SizedBox(height: 16),
      ],
      if (plan.duplicates.isNotEmpty) ...[
        BookImportDuplicatesCard(
          duplicates: plan.duplicates,
          onMerge: onMerge,
          onKeepApart: onKeepApart,
        ),
        const SizedBox(height: 16),
      ],
      if (plan.issues.isEmpty &&
          (plan.alreadyAvailable.isNotEmpty ||
              plan.catalogueBookCount > 0)) ...[
        BookImportExistingNotice(plan: plan),
        const SizedBox(height: 16),
      ],
      if (plan.issues.isNotEmpty)
        BookImportIssuesCard(plan: plan, onFix: onFix, onDownload: onDownload)
      else if (plan.isReady || isImporting || isFinished)
        BookImportPreviewSection(
          plan: plan,
          results: results,
          isImporting: isImporting,
          isFinished: isFinished,
          failedCount: failedCount,
          copiesAdded: copiesAdded,
          onImport: onImport,
          onReset: onReset,
        ),
    ],
  );
}
