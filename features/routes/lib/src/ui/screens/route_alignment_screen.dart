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

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final provider = context.watch<RouteAlignmentProvider>();

    final query = _searchController.text.trim().toLowerCase();
    final filteredRoutes = provider.routes.where((r) {
      if (_selectedMode != null && r.mode != _selectedMode) return false;
      if (query.isNotEmpty) {
        final matchesNo = r.routeNo.toLowerCase().contains(query);
        final matchesVeh = r.vehicleNumber?.toLowerCase().contains(query) ?? false;
        return matchesNo || matchesVeh;
      }
      return true;
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Route Road Alignment'),
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Reload Routes',
            onPressed: () => provider.fetchRoutes(),
          ),
        ],
      ),
      body: IcueCenteredBody(
        child: Column(
          children: [
            // Filter & Search Header
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Column(
                children: [
                  TextField(
                    controller: _searchController,
                    decoration: InputDecoration(
                      hintText: 'Search by route number or vehicle...',
                      prefixIcon: const Icon(Icons.search_rounded),
                      suffixIcon: _searchController.text.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.clear_rounded),
                              onPressed: () => _searchController.clear(),
                            )
                          : null,
                      filled: true,
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      FilterChip(
                        label: const Text('All'),
                        selected: _selectedMode == null,
                        onSelected: (_) => setState(() => _selectedMode = null),
                      ),
                      const SizedBox(width: 8),
                      FilterChip(
                        label: const Text('Pickup'),
                        selected: _selectedMode == RouteMode.pickup,
                        onSelected: (_) =>
                            setState(() => _selectedMode = RouteMode.pickup),
                      ),
                      const SizedBox(width: 8),
                      FilterChip(
                        label: const Text('Drop'),
                        selected: _selectedMode == RouteMode.drop,
                        onSelected: (_) =>
                            setState(() => _selectedMode = RouteMode.drop),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const Divider(height: 1),

            // Route List
            Expanded(
              child: provider.isLoadingRoutes
                  ? const Center(child: CircularProgressIndicator())
                  : filteredRoutes.isEmpty
                      ? Center(
                          child: Text(
                            query.isNotEmpty
                                ? 'No routes matching "$query"'
                                : 'No routes available',
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.all(16),
                          itemCount: filteredRoutes.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 10),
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

class _RouteCard extends StatelessWidget {
  const _RouteCard({required this.route, required this.onAlignTap});

  final Routee route;
  final VoidCallback onAlignTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isPickup = route.mode == RouteMode.pickup;

    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: theme.colorScheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: isPickup
                    ? Colors.blue.withValues(alpha: 0.12)
                    : Colors.purple.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                isPickup ? Icons.wb_sunny_rounded : Icons.nights_stay_rounded,
                color: isPickup ? Colors.blue.shade700 : Colors.purple.shade700,
                size: 22,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Route ${route.routeNo}',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Vehicle: ${route.vehicleNumber ?? 'Unassigned'} • ${route.points.length} stops',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            ElevatedButton.icon(
              onPressed: onAlignTap,
              icon: const Icon(Icons.auto_fix_high_rounded, size: 16),
              label: const Text('Align'),
              style: ElevatedButton.styleFrom(
                visualDensity: VisualDensity.compact,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
