import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:icue_firebase/icue_firebase.dart' show callableErrorMessage;
import 'package:icue_ui/icue_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:school_library/school_library.dart';
import 'package:school_library/src/export/catalogue_export.dart';
import 'package:school_library/src/ui/catalogue/widgets/book_card.dart';
import 'package:school_library/src/ui/catalogue/widgets/catalogue_empty_states.dart';
import 'package:school_library/src/ui/catalogue/widgets/catalogue_filter_header.dart';
import 'package:school_library/src/ui/catalogue/widgets/catalogue_table.dart';
import 'package:school_library/src/ui/catalogue/widgets/print_library_labels.dart';
import 'package:school_library/src/ui/shared/library_filter.dart';

class CataloguePage extends StatefulWidget {
  const CataloguePage({super.key, this.categoryId});

  final String? categoryId;

  @override
  State<CataloguePage> createState() => _CataloguePageState();
}

class _CataloguePageState extends State<CataloguePage> {
  final _searchController = TextEditingController();
  bool _downloading = false;

  /// What the barcode print is doing, shown full screen; null when idle.
  String? _printStep;

  @override
  void initState() {
    super.initState();
    final libraryProvider = context.read<LibraryProvider>();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (libraryProvider.categories.isEmpty) {
        await libraryProvider.loadMasters();
      }
      unawaited(libraryProvider.loadStandards());
      await libraryProvider.loadBooks(
        search: '',
        categoryId: widget.categoryId,
        clearCategory: widget.categoryId == null,
      );
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _open(LibraryBook book) =>
      context.push('${LibraryRoutes.libraryBookDetails}?id=${book.id}');

  /// Saves every title matching the current search and filters as an Excel workbook.
  Future<void> _download() async {
    final libraryProvider = context.read<LibraryProvider>();
    setState(() => _downloading = true);
    final List<LibraryBook> books;
    final Map<String, List<String>> accessionNumbers;
    try {
      books = await libraryProvider.exportBooks();
      accessionNumbers = await libraryProvider.exportAccessionNumbers(books);
    } catch (error) {
      if (mounted) IcueToast.error(context, callableErrorMessage(error));
      return;
    } finally {
      if (mounted) setState(() => _downloading = false);
    }
    if (!mounted) return;
    if (books.isEmpty) return IcueToast.info(context, 'No books to download');
    final rows = catalogueExportRows(
      books,
      categoryName: libraryProvider.categoryName,
      className: libraryProvider.className,
      libraryName: libraryProvider.libraryName,
      accessionNumbers: accessionNumbers,
    );
    final saved = await saveFileBytes(
      'books-catalogue-${todayIST()}.xlsx',
      catalogueWorkbook(rows),
      'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
    );
    if (!mounted) return;
    if (!saved) return IcueToast.info(context, 'Download cancelled');
    final count = books.length;
    IcueToast.success(
      context,
      'Downloaded $count ${count == 1 ? 'book' : 'books'} as Excel${count >= LibraryService.bookExportLimit ? '. The limit was reached; narrow the filters for the rest.' : ''}',
    );
  }

  Future<void> _printLabels() async {
    final schoolLibrary = await pickLabelLibrary(context);
    if (schoolLibrary == null || !mounted) return;
    await printLibraryLabels(
      context,
      schoolLibrary,
      onStep: (step) {
        if (mounted) setState(() => _printStep = step);
      },
    );
  }

  void _clearFilters() {
    _searchController.clear();
    final libraryProvider = context.read<LibraryProvider>();
    libraryProvider.loadBooks(
      search: '',
      clearCategory: true,
      clearClass: true,
      clearLibrary: true,
      clearStatus: true,
    );
  }

  @override
  Widget build(BuildContext context) {
    final libraryProvider = context.watch<LibraryProvider>();
    final isWide = context.isWide;
    final books = libraryProvider.books.items;
    final statusFilter = CatalogueStatusFilter.of(libraryProvider.bookStatus);
    void setStatus(CatalogueStatusFilter filter) => libraryProvider.loadBooks(
      status: filter.status,
      clearStatus: filter.status == null,
    );

    final isFiltered =
        libraryProvider.bookSearch.isNotEmpty ||
        libraryProvider.bookCategoryId != null ||
        libraryProvider.bookClassId != null ||
        libraryProvider.bookLibraryId != null ||
        libraryProvider.bookStatus != null;

    return IcueLoadingOverlay(
      message: _printStep,
      detail: 'Please keep this page open.',
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Books Catalogue'),
          actions: [
            if (!isWide)
              IconButton(
                tooltip: 'Print barcodes',
                icon: const Icon(Icons.print_outlined),
                onPressed: _printLabels,
              ),
            if (!isWide)
              IconButton(
                tooltip: 'Download Excel',
                icon: const Icon(Icons.download_rounded),
                onPressed: _downloading ? null : _download,
              ),
            if (!isWide)
              IconButton(
                tooltip: 'Import books',
                icon: const Icon(Icons.upload_file_rounded),
                onPressed: () =>
                    context.pushNamed(LibraryRoutes.libraryBookImportName),
              ),
          ],
        ),
        floatingActionButton: !isWide
            ? FloatingActionButton.extended(
                onPressed: () =>
                    context.pushNamed(LibraryRoutes.libraryBookFormName),
                icon: const Icon(Icons.add_rounded),
                label: const Text('Book'),
              )
            : null,
        body: isWide
            ? Padding(
                padding: const EdgeInsets.all(16),
                child: CatalogueTable(
                  books: books,
                  statusFilter: statusFilter,
                  onStatusChanged: setStatus,
                  onOpen: _open,
                  onClearFilters: _clearFilters,
                  onDownload: _downloading ? null : _download,
                  onPrintLabels: _printLabels,
                ),
              )
            : Column(
                children: [
                  LibraryFilterDropdown(
                    libraries: libraryProvider.libraries,
                    value: libraryProvider.bookLibraryId,
                    onChanged: (value) => libraryProvider.loadBooks(
                      libraryId: value,
                      clearLibrary: value == null,
                    ),
                  ),
                  CatalogueFilterHeader(
                    searchController: _searchController,
                    selectedCategoryId: libraryProvider.bookCategoryId,
                    selectedClassId: libraryProvider.bookClassId,
                    standards: libraryProvider.standards,
                    statusFilter: statusFilter,
                    categories: libraryProvider.categories,
                    isWide: isWide,
                    totalCount: libraryProvider.books.total ?? books.length,
                    onSearchSubmitted: (value) =>
                        libraryProvider.loadBooks(search: value.trim()),
                    onClearSearch: () {
                      _searchController.clear();
                      libraryProvider.loadBooks(search: '');
                    },
                    onCategoryChanged: (value) => libraryProvider.loadBooks(
                      categoryId: value,
                      clearCategory: value == null,
                    ),
                    onClassChanged: (value) => libraryProvider.loadBooks(
                      classId: value,
                      clearClass: value == null,
                    ),
                    onStatusChanged: setStatus,
                    onAddBook: () =>
                        context.pushNamed(LibraryRoutes.libraryBookFormName),
                    onRefresh: () => libraryProvider.loadBooks(
                      search: _searchController.text.trim(),
                    ),
                  ),
                  const Divider(height: 1),
                  Expanded(
                    child: libraryProvider.books.loading && books.isEmpty
                        ? const IcueSkeletonCardList()
                        : books.isEmpty
                        ? (!isFiltered
                              ? CatalogueInitialEmptyState(
                                  onAdd: () => context.pushNamed(
                                    LibraryRoutes.libraryBookFormName,
                                  ),
                                )
                              : CatalogueNoResultsState(
                                  searchQuery: libraryProvider.bookSearch,
                                  onClear: _clearFilters,
                                ))
                        : RefreshIndicator(
                            onRefresh: () => libraryProvider.loadBooks(
                              search: _searchController.text.trim(),
                            ),
                            child: IcueAdaptiveCardList(
                              padding: const EdgeInsets.all(12),
                              spacing: 8,
                              itemCount: books.length,
                              footer: IcueLoadMoreFooter.of(
                                libraryProvider.books,
                              ),
                              itemBuilder: (context, index) {
                                final book = books[index];
                                return BookCard(
                                  book: book,
                                  categoryName:
                                      libraryProvider
                                          .category(book.categoryId)
                                          ?.name ??
                                      '—',
                                  classNames: [
                                    for (final classId in book.classIds)
                                      libraryProvider.className(classId),
                                  ],
                                  onTap: () => _open(book),
                                );
                              },
                            ),
                          ),
                  ),
                ],
              ),
      ),
    );
  }
}
