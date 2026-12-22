import 'dart:async';

import 'package:icue_firebase/icue_firebase.dart';
import 'package:icue_ui/icue_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:school_library/school_library.dart';
import 'package:school_library/src/import/book_import.dart';
import 'package:school_library/src/import/book_import_existing_lookup.dart';
import 'package:school_library/src/import/book_import_matching.dart';
import 'package:school_library/src/import/concurrent.dart';
import 'package:school_library/src/import/import_pacer.dart';
import 'package:school_library/src/import/spreadsheet.dart';
import 'package:school_library/src/ui/catalogue/widgets/book_import_review_card.dart';
import 'package:school_library/src/ui/catalogue/widgets/book_import_template_card.dart';
import 'package:school_library/src/ui/catalogue/widgets/book_import_unfinished_card.dart';
import 'package:school_library/src/ui/catalogue/widgets/book_import_upload_card.dart';
import 'package:school_library/src/ui/catalogue/widgets/last_copy_number.dart';
import 'package:school_library/src/ui/libraries/widgets/library_category_dialog.dart';

/// Adds many books (and their copies) from a filled-in CSV or Excel template.
class BookImportPage extends StatefulWidget {
  const BookImportPage({super.key});

  @override
  State<BookImportPage> createState() => _BookImportPageState();
}

class _BookImportPageState extends State<BookImportPage> {
  String? _fileName;
  String? _problem;
  BookImportPlan? _plan;
  bool _importing = false;
  bool _finished = false;
  final _results = <int, BookImportResult>{};

  /// The chosen file's rows and the user's answers about its columns and values; the plan is
  /// made again from them after every answer.
  List<List<String>>? _rows;
  var _choices = const BookImportChoices();

  /// What the library already holds of the file, looked up once per barcode and book.
  late final _existing = BookImportExistingLookup(
    context.read<LibraryProvider>().service,
  );

  var _planGeneration = 0;

  /// What the page is doing while it reads or checks the file, shown in the full-screen loader;
  /// null when idle.
  String? _busy;

  /// Breaks long reading and checking into slices, drawing a frame between them so the loader
  /// keeps moving.
  ImportPacer _pacer() =>
      ImportPacer(pause: () => WidgetsBinding.instance.endOfFrame);

  /// Shows [message] and waits until it is on screen, so the loader appears before the slow,
  /// synchronous parsing that follows (one frame to build, one to paint the overlay).
  Future<void> _showBusy(String message) async {
    if (!mounted) return;
    setState(() => _busy = message);
    await WidgetsBinding.instance.endOfFrame;
    await WidgetsBinding.instance.endOfFrame;
  }

  /// The library every copy of this import goes into: the only one a user has, else the one chosen.
  String? _libraryId;

  List<SchoolLibrary> _activeLibraries(LibraryProvider libraryProvider) =>
      libraryProvider.libraries.where((library) => library.active).toList();

  @override
  void initState() {
    super.initState();
    // Opened directly (a reload or a link), the page has no libraries yet: the picker needs them.
    final libraryProvider = context.read<LibraryProvider>();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      unawaited(libraryProvider.loadStandards());
      unawaited(libraryProvider.loadUnfinishedImports());
      if (libraryProvider.libraries.isEmpty ||
          libraryProvider.categories.isEmpty) {
        await libraryProvider.loadMasters();
      }
    });
  }

  String? _selectedLibraryId(LibraryProvider libraryProvider) {
    final libraries = _activeLibraries(libraryProvider);
    return libraries.length == 1 ? libraries.single.id : _libraryId;
  }

  Future<void> _download(String format) async {
    final saved = format == 'xlsx'
        ? await saveFileBytes(
            'books-import-template.xlsx',
            bookImportTemplateXlsx(),
            'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
          )
        : await saveCsvFile(
            'books-import-template.csv',
            bookImportTemplateCsv(),
          );
    if (saved && mounted) _toast('Template downloaded');
  }

  void _toast(String message) => IcueToast.success(context, message);

  void _reset() {
    setState(() {
      _fileName = null;
      _problem = null;
      _plan = null;
      _importing = false;
      _finished = false;
      _results.clear();
      _rows = null;
      _choices = const BookImportChoices();
    });
  }

  Future<void> _choose() async {
    final libraryProvider = context.read<LibraryProvider>();
    final libraryId = _selectedLibraryId(libraryProvider);
    if (libraryId == null) return;
    final file = await pickSpreadsheet();
    if (file == null || !mounted) return;
    setState(() {
      _fileName = file.name;
      _rows = null;
      _plan = null;
      _problem = null;
      _results.clear();
      _finished = false;
    });
    try {
      await _showBusy('Getting the library\'s categories and classes…');
      if (libraryProvider.categories.isEmpty) {
        await libraryProvider.loadMasters();
      }
      await libraryProvider.loadStandards();
      await _showBusy('Reading ${file.name}…');
      _rows = await readSheetRows(file.name, file.bytes, pacer: _pacer());
      _choices = const BookImportChoices();
      _existing.forget();
      await _replan();
    } on FormatException catch (error) {
      // errors:ok a FormatException is the user's file being invalid, shown as the problem.
      setState(() {
        _fileName = file.name;
        _rows = null;
        _plan = null;
        _problem = error.message;
      });
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _fileName = file.name;
        _rows = null;
        _plan = null;
        _problem = 'Could not read the file: ${callableErrorMessage(error)}';
      });
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  /// Plans the chosen file again with the current answers. Every check runs now, before anything
  /// is written.
  Future<void> _replan() async {
    final rows = _rows;
    final libraryProvider = context.read<LibraryProvider>();
    final libraryId = _selectedLibraryId(libraryProvider);
    if (rows == null || libraryId == null) return;
    final generation = ++_planGeneration;
    try {
      final rowCount = rows.length - 1;
      await _showBusy('Checking $rowCount ${rowCount == 1 ? 'row' : 'rows'}…');
      final plan = await planBookImport(
        rows,
        _lookups(libraryProvider, libraryId),
        choices: _choices,
        pacer: _pacer(),
      );
      final existing = await _existing.check(plan, libraryId, _showBusy);
      if (!mounted || generation != _planGeneration) return;
      setState(() {
        _busy = null;
        _plan = plan.withExisting(existing);
        _problem =
            plan.books.isEmpty &&
                plan.issues.isEmpty &&
                plan.values.isEmpty &&
                plan.columnProblems.isEmpty
            ? 'The file has no rows'
            : null;
        _results.clear();
        _finished = false;
      });
    } on FormatException catch (error) {
      // errors:ok a FormatException is the user's file being invalid, shown as the problem.
      if (!mounted) return;
      setState(() {
        _busy = null;
        _plan = null;
        _problem = error.message;
      });
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = null;
        _plan = null;
        _problem = 'Could not check the file: ${callableErrorMessage(error)}';
      });
    }
  }

  void _chooseColumn(String header, String key) {
    _choices = _choices.withColumn(header, key);
    _replan();
  }

  /// Creates a category a sheet names, without leaving the import. Written as `Parent > Child`
  /// with an existing parent, it becomes a subcategory; once saved, the sheet's name finds it.
  Future<void> _createCategory(String name) async {
    final libraryProvider = context.read<LibraryProvider>();
    final libraryId = _selectedLibraryId(libraryProvider);
    if (libraryId == null) return;
    final parts = [
      for (final part in name.split('>'))
        if (part.trim().isNotEmpty) part.trim(),
    ];
    final parent = parts.length == 2
        ? libraryProvider.topCategories
              .where(
                (category) =>
                    category.libraryId == libraryId &&
                    category.active &&
                    category.name.toLowerCase() == parts.first.toLowerCase(),
              )
              .firstOrNull
        : null;
    await LibraryCategoryDialog.show(
      context,
      initialName: parts.lastOrNull ?? name,
      parentId: parent?.id,
      libraryId: libraryId,
    );
    if (mounted) await _replan();
  }

  /// Uses values typed on this page instead of the sheet's; the file itself is not changed.
  void _fixCells(List<(int, String, String)> cells) {
    _choices = _choices.withCells(cells);
    _replan();
  }

  /// Merges look-alike books and, in the same step, keeps apart the ones the user left out.
  void _merge(List<(int, String, String)> cells, List<String> keptApart) {
    _choices = _choices.withCells(cells).withKeptApart(keptApart);
    _replan();
  }

  void _keepApart(List<String> keys) {
    _choices = _choices.withKeptApart(keys);
    _replan();
  }

  void _undoFixes() {
    _choices = _choices.withoutCells();
    _replan();
  }

  void _chooseValue(String column, String sheetValue, String option) {
    _choices = _choices.withValue(column, sheetValue, option);
    _replan();
  }

  BookImportLookups _lookups(
    LibraryProvider libraryProvider,
    String libraryId,
  ) {
    final categoryIds = <String, String?>{};
    final categoryOptions = <BookImportOption>[];
    void add(String name, String id) => categoryIds[name.toLowerCase()] =
        categoryIds.containsKey(name.toLowerCase()) ? null : id;
    for (final category in libraryProvider.categories.where(
      (category) => category.active && category.libraryId == libraryId,
    )) {
      add(category.name, category.id);
      final parent = libraryProvider.category(category.parentId);
      if (parent != null) add('${parent.name} > ${category.name}', category.id);
      categoryOptions.add(
        BookImportOption(
          category.id,
          parent == null ? category.name : '${parent.name} > ${category.name}',
        ),
      );
    }
    categoryOptions.sort(
      (first, second) => first.label.compareTo(second.label),
    );
    return BookImportLookups(
      libraryId: libraryId,
      categoryIds: categoryIds,
      categoryOptions: categoryOptions,
      classIds: {
        for (final standard in libraryProvider.standards)
          standard.name.toLowerCase(): standard.id,
      },
      classOptions: [
        for (final standard in libraryProvider.standards)
          BookImportOption('${standard.id}', standard.name),
      ],
    );
  }

  /// Writes every book under one import, then finishes it: the counts, search and the single audit
  /// entry are done once at the end, not per book.
  Future<void> _import() async {
    final libraryProvider = context.read<LibraryProvider>();
    final libraryId = _selectedLibraryId(libraryProvider);
    if (libraryId == null) return;
    // An unfinished import's copies are not counted yet, so this file's check would miss them.
    if (libraryProvider.unfinishedImports.any(
      (record) => record.libraryId == libraryId,
    )) {
      IcueToast.warning(
        context,
        'Finish your unfinished import first, so its books are not added again.',
      );
      return;
    }
    setState(() {
      _importing = true;
      _results.clear();
    });
    final books = _plan!.books;
    final String importId;
    final List<List<Map<String, Object?>>> batches;
    try {
      importId = await libraryProvider.startImport(
        fileName: _fileName ?? 'Books import',
        libraryId: libraryId,
      );
      batches = await libraryProvider.reserveImportBarcodes([
        for (final book in books) book.copyBatches,
      ]);
    } on Object catch (error) {
      if (mounted) {
        setState(() => _importing = false);
        IcueToast.error(context, callableErrorMessage(error));
      }
      return;
    }
    // Books are independent, so a few run at once; each one's copies go in order.
    await forEachConcurrently(
      List.generate(books.length, (index) => index),
      10,
      (index) async {
        final book = books[index];
        final result = await libraryProvider.importBook(
          importId,
          book.book,
          batches[index],
          '$importId-${book.firstLine}',
          catalogueId: book.catalogueId,
        );
        if (mounted) setState(() => _results[book.firstLine] = result);
      },
    );
    await _finishImport(importId);
    if (!mounted) return;
    await libraryProvider.loadBooks();
    if (mounted) {
      setState(() {
        _importing = false;
        _finished = true;
      });
    }
  }

  /// Counts import [importId]; on failure it stays in the unfinished list to finish again.
  Future<void> _finishImport(String importId) async {
    final libraryProvider = context.read<LibraryProvider>();
    await _showBusy('Updating book counts and search…');
    final totals = await libraryProvider.finishImport(importId);
    if (!mounted) return;
    setState(() => _busy = null);
    if (totals == null) {
      await libraryProvider.loadUnfinishedImports();
      if (mounted) {
        IcueToast.warning(
          context,
          'The books are saved, but the import could not be finished. Try "Finish import" again.',
        );
      }
    }
  }

  Future<void> _finishUnfinished(LibraryImport record) async {
    await _finishImport(record.id);
    if (!mounted) return;
    await context.read<LibraryProvider>().loadBooks();
    // The finished import's copies now count as already in the library: check the file again.
    _existing.forget();
    if (_rows != null && !_importing) await _replan();
  }

  Future<void> _downloadProblems(BookImportPlan plan) async {
    final rows = plan.problemRows();
    final saved = await saveCsvFile(
      'books-import-problems.csv',
      toCsv(rows.first, rows.skip(1).toList()),
    );
    if (saved && mounted) _toast('List of rows to fix downloaded');
  }

  int get _copiesAdded =>
      _results.values.fold(0, (total, result) => total + result.copiesAdded);

  @override
  Widget build(BuildContext context) {
    final plan = _plan;
    final failed = _results.values
        .where((result) => result.error != null)
        .length;
    final isWide = context.isWide;

    final libraryProvider = context.watch<LibraryProvider>();
    final libraries = _activeLibraries(libraryProvider);
    final templateCard = BookImportTemplateCard(onDownload: _download);
    final uploadCard = BookImportUploadCard(
      fileName: _fileName,
      problem: _problem,
      isImporting: _importing,
      onChoose: _choose,
      enabled: _selectedLibraryId(libraryProvider) != null,
      disabledMessage: libraryProvider.isLoading
          ? 'Loading libraries…'
          : libraries.isEmpty
          ? 'There is no active library to import into. Add or activate one in Libraries first.'
          : null,
    );

    return IcueLoadingOverlay(
      message: _busy,
      detail:
          'Large files can take a little while. Please keep this page open.',
      child: Scaffold(
        appBar: AppBar(title: const Text('Import books')),
        body: IcueCenteredBody(
          maxWidth: double.infinity,
          child: ListView(
            padding: EdgeInsets.all(isWide ? 24 : 16),
            children: [
              if (libraryProvider.unfinishedImports.isNotEmpty) ...[
                BookImportUnfinishedCard(
                  imports: libraryProvider.unfinishedImports,
                  busy: _importing || _busy != null,
                  onFinish: _finishUnfinished,
                ),
                const SizedBox(height: 16),
              ],
              if (libraries.length > 1) ...[
                IcueFormSectionCard(
                  title: 'Import into library',
                  icon: Icons.local_library_outlined,
                  children: [
                    IcueDropdown<String>(
                      value: _libraryId,
                      items: [
                        for (final library in libraries)
                          DropdownMenuItem(
                            value: library.id,
                            child: Text(library.name),
                          ),
                      ],
                      onChanged: _importing
                          ? null
                          : (value) {
                              _reset();
                              setState(() => _libraryId = value);
                            },
                      label: 'Library',
                      hintText: 'Choose where these books go',
                    ),
                  ],
                ),
                const SizedBox(height: 16),
              ],
              // With several libraries, nothing else shows until one is chosen.
              if (libraries.length < 2 || _libraryId != null) ...[
                // Rebuilt when an import starts or ends, so it reads the new number.
                LastCopyNumber(key: ValueKey(_importing)),
                if (isWide)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: templateCard),
                      const SizedBox(width: 16),
                      Expanded(child: uploadCard),
                    ],
                  )
                else ...[
                  templateCard,
                  uploadCard,
                ],
                if (plan != null && _problem == null) ...[
                  const SizedBox(height: 16),
                  BookImportReviewCard(
                    plan: plan,
                    results: _results,
                    isImporting: _importing,
                    isFinished: _finished,
                    failedCount: failed,
                    copiesAdded: _copiesAdded,
                    changedCount:
                        _choices.cells.length + _choices.keptApart.length,
                    onUndo: _undoFixes,
                    onMerge: _merge,
                    onKeepApart: _keepApart,
                    onColumn: _chooseColumn,
                    onValue: _chooseValue,
                    onCreateCategory: _createCategory,
                    onFix: _fixCells,
                    onDownload: () => _downloadProblems(plan),
                    onImport: _import,
                    onReset: _reset,
                  ),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }
}
