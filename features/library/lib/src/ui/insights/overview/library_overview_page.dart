import 'package:icue_firebase/icue_firebase.dart';
import 'package:icue_ui/icue_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:school_library/school_library.dart';
import 'package:school_library/src/ui/home/library_home_page.dart';
import 'package:school_library/src/ui/insights/overview/widgets/overview_attention_card.dart';
import 'package:school_library/src/ui/insights/overview/widgets/overview_due_next_card.dart';
import 'package:school_library/src/ui/insights/overview/widgets/overview_kpi_grid.dart';
import 'package:school_library/src/ui/insights/overview/widgets/overview_quick_actions.dart';

/// The Library landing page: the tile grid on phones, the [LibraryOverviewPage] on wide screens.
class LibraryLanding extends StatelessWidget {
  const LibraryLanding({super.key});

  @override
  Widget build(BuildContext context) =>
      context.isWide ? const LibraryOverviewPage() : const LibraryHomePage();
}

const _targets = <String, String>{
  'lost': LibraryRoutes.libraryIncidents,
  'damaged': LibraryRoutes.libraryIncidents,
  'overdue': LibraryRoutes.libraryCirculation,
  'fines': LibraryRoutes.libraryFines,
};

/// Everything about the Library at a glance (FRS 11.1): figures, what needs attention, what is due next.
class LibraryOverviewPage extends StatefulWidget {
  const LibraryOverviewPage({super.key});

  @override
  State<LibraryOverviewPage> createState() => _LibraryOverviewPageState();
}

class _LibraryOverviewPageState extends State<LibraryOverviewPage> {
  String? _libraryId;
  Stream<Map<String, num?>>? _stats;

  Future<void> _load() async {
    final libraryProvider = context.read<LibraryProvider>();
    final library = libraryProvider.libraries
        .where((schoolLibrary) => schoolLibrary.id == _libraryId)
        .firstOrNull;
    setState(() => _stats = libraryProvider.watchDashboard(library: library));
    await libraryProvider.loadDueNext(library: library);
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _load();
      // Only the Library filter needs these, so the figures do not wait for them.
      final libraryProvider = context.read<LibraryProvider>();
      if (libraryProvider.libraries.isEmpty) libraryProvider.loadMasters();
    });
  }

  @override
  Widget build(BuildContext context) {
    final libraryProvider = context.watch<LibraryProvider>();
    final wide = context.isWide;

    final filter = !libraryProvider.showLibraryFilter
        ? const SizedBox.shrink()
        : SizedBox(
            width: wide ? 240 : double.infinity,
            child: DropdownButtonFormField<String?>(
              initialValue: libraryProvider.restricted
                  ? (_libraryId ?? libraryProvider.libraries.firstOrNull?.id)
                  : _libraryId,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Library',
                prefixIcon: Icon(Icons.local_library_outlined, size: 18),
                isDense: true,
              ),
              items: [
                if (!libraryProvider.restricted)
                  const DropdownMenuItem(child: Text('All libraries')),
                for (final schoolLibrary in libraryProvider.libraries.where(
                  (schoolLibrary) => schoolLibrary.active,
                ))
                  DropdownMenuItem(
                    value: schoolLibrary.id,
                    child: Text(
                      schoolLibrary.name,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              onChanged: (value) {
                _libraryId = value;
                _load();
              },
            ),
          );

    return Scaffold(
      appBar: AppBar(title: const Text('Overview')),
      body: StreamBuilder<Map<String, num?>>(
        stream: _stats,
        builder: (context, snapshot) {
          // Also waiting right after the filter changes, when `data` is still the previous library's.
          final loading =
              snapshot.connectionState == ConnectionState.none ||
              snapshot.connectionState == ConnectionState.waiting;
          final stats = loading ? null : snapshot.data;
          final failed = !loading && snapshot.hasError;
          final error = snapshot.error ?? libraryProvider.dueNextError;
          final attention = OverviewAttentionCard(
            stats: stats,
            targets: _targets,
          );
          final dueNext = OverviewDueNextCard(libraryProvider: libraryProvider);
          return ListView(
            padding: EdgeInsets.all(wide ? 24 : 16),
            children: [
              if (wide)
                Row(
                  children: [
                    const Expanded(child: OverviewQuickActions()),
                    const SizedBox(width: 16),
                    filter,
                  ],
                )
              else ...[
                filter,
                const SizedBox(height: 12),
                const OverviewQuickActions(),
              ],
              if (error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(
                    callableErrorMessage(error),
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              const SizedBox(height: 20),
              // After a failure the error above stands alone: zeros would read as real figures.
              if (!failed) ...[
                OverviewKpiGrid(stats: stats),
                const SizedBox(height: 16),
              ],
              if (wide)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 3, child: dueNext),
                    if (!failed) ...[
                      const SizedBox(width: 16),
                      Expanded(flex: 2, child: attention),
                    ],
                  ],
                )
              else ...[
                if (!failed) ...[attention, const SizedBox(height: 16)],
                dueNext,
              ],
            ],
          );
        },
      ),
    );
  }
}
