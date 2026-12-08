import 'package:icue_ui/icue_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:routes/src/models/routes.dart';
import 'package:routes/src/providers/route_alignment_provider.dart';
import 'package:routes/src/ui/widgets/route_alignment_dialog.dart';

class RouteAlignmentScreen extends StatefulWidget {
  const RouteAlignmentScreen({super.key});

  @override
  State<RouteAlignmentScreen> createState() => _RouteAlignmentScreenState();
}

class _RouteAlignmentScreenState extends State<RouteAlignmentScreen> {
  final TextEditingController _searchController = TextEditingController();
  RouteMode? _selectedMode;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<RouteAlignmentProvider>().fetchRoutes();
    });
    _searchController.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _clearFilters() {
    _searchController.clear();
    setState(() => _selectedMode = null);
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<RouteAlignmentProvider>();

    final query = _searchController.text.trim().toLowerCase();
    final filteredRoutes = provider.routes.where((route) {
      if (_selectedMode != null && route.mode != _selectedMode) return false;
      return route.routeNo.toLowerCase().contains(query);
    }).toList();
    final isFiltered = query.isNotEmpty || _selectedMode != null;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Route Road Alignment'),
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Reload routes',
            onPressed: provider.fetchRoutes,
          ),
        ],
      ),
      body: IcueCenteredBody(
        child: Column(
          children: [
            _FilterBar(
              searchController: _searchController,
              selectedMode: _selectedMode,
              onModeChanged: (mode) => setState(() => _selectedMode = mode),
            ),
            Expanded(
              child: provider.isLoadingRoutes
                  ? const Center(child: CircularProgressIndicator())
                  : filteredRoutes.isEmpty && isFiltered
                  ? IcueEmptyState.noResults(
                      title: 'No routes match your filters',
                      actionLabel: 'Clear filters',
                      onAction: _clearFilters,
                    )
                  : IcueAdaptiveCardList(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                      spacing: 12,
                      itemCount: filteredRoutes.length,
                      emptyMessage: 'No routes available',
                      emptyIcon: Icons.route_outlined,
                      itemBuilder: (context, index) {
                        final route = filteredRoutes[index];
                        return _RouteCard(
                          route: route,
                          onAlignTap: () {
                            provider.startAlignment(route);
                            RouteAlignmentDialog.show(context, route);
                          },
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FilterBar extends StatelessWidget {
  const _FilterBar({
    required this.searchController,
    required this.selectedMode,
    required this.onModeChanged,
  });

  final TextEditingController searchController;
  final RouteMode? selectedMode;
  final ValueChanged<RouteMode?> onModeChanged;

  @override
  Widget build(BuildContext context) {
    final search = TextField(
      controller: searchController,
      decoration: InputDecoration(
        hintText: 'Search by route number',
        prefixIcon: const Icon(Icons.search_rounded),
        suffixIcon: searchController.text.isEmpty
            ? null
            : IconButton(
                icon: const Icon(Icons.clear_rounded),
                tooltip: 'Clear search',
                onPressed: searchController.clear,
              ),
        isDense: true,
      ),
    );
    final modes = SegmentedButton<RouteMode?>(
      showSelectedIcon: false,
      style: const ButtonStyle(visualDensity: VisualDensity.compact),
      segments: const [
        ButtonSegment(value: null, label: Text('All')),
        ButtonSegment(
          value: RouteMode.pickup,
          label: Text('Pickup'),
          icon: Icon(Icons.wb_sunny_outlined, size: 18),
        ),
        ButtonSegment(
          value: RouteMode.drop,
          label: Text('Drop'),
          icon: Icon(Icons.nights_stay_outlined, size: 18),
        ),
      ],
      selected: {selectedMode},
      onSelectionChanged: (selection) => onModeChanged(selection.first),
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: LayoutBuilder(
        builder: (context, constraints) =>
            constraints.maxWidth >= IcueBreakpoints.table
            ? Row(
                children: [
                  Expanded(child: search),
                  const SizedBox(width: 12),
                  modes,
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [search, const SizedBox(height: 10), modes],
              ),
      ),
    );
  }
}

class _RouteCard extends StatelessWidget {
  const _RouteCard({required this.route, required this.onAlignTap});

  final Routee route;
  final VoidCallback onAlignTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isPickup = route.mode == RouteMode.pickup;
    final modeColor = isPickup ? Colors.blue.shade700 : Colors.purple.shade700;

    return Card(
      margin: EdgeInsets.zero,
      elevation: 0,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: colors.outlineVariant),
      ),
      child: InkWell(
        onTap: onAlignTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: modeColor.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  isPickup ? Icons.wb_sunny_rounded : Icons.nights_stay_rounded,
                  color: modeColor,
                  size: 22,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      route.routeNo,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 6),
                    IcueStatusPill(
                      label: isPickup ? 'Pickup' : 'Drop',
                      color: modeColor,
                      compact: true,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              ElevatedButton.icon(
                onPressed: onAlignTap,
                icon: const Icon(Icons.auto_fix_high_rounded, size: 18),
                label: const Text('Align'),
                // The app theme makes buttons full width; inside a row that
                // squeezes the route details to one letter per line.
                style: ElevatedButton.styleFrom(
                  minimumSize: const Size(0, 40),
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  textStyle: theme.textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
