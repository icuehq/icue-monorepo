import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:routes/src/models/routes.dart';
import 'package:routes/src/providers/route_alignment_provider.dart';

class RouteAlignmentDialog extends StatelessWidget {
  const RouteAlignmentDialog({required this.route, super.key});

  final Routee route;

  static Future<void> show(BuildContext context, Routee route) {
    final isWide = MediaQuery.of(context).size.width >= 640;
    if (isWide) {
      return showDialog<void>(
        context: context,
        builder: (_) => Dialog(
          backgroundColor: Theme.of(context).colorScheme.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          clipBehavior: Clip.antiAlias,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 540),
            child: RouteAlignmentDialog(route: route),
          ),
        ),
      );
    }
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => RouteAlignmentDialog(route: route),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final provider = context.watch<RouteAlignmentProvider>();

    return Container(
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(24),
      ),
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 16,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Drag handle
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: theme.colorScheme.onSurfaceVariant.withValues(
                  alpha: 0.4,
                ),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 16),
          // Header
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: theme.colorScheme.primaryContainer,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  Icons.alt_route_rounded,
                  color: theme.colorScheme.onPrimaryContainer,
                  size: 24,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      route.routeNo,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      '${route.mode.label} Mode • Road Alignment',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                icon: const Icon(Icons.close_rounded),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
          const SizedBox(height: 20),
          _buildContent(context, provider),
        ],
      ),
    );
  }

  Widget _buildContent(BuildContext context, RouteAlignmentProvider provider) {
    switch (provider.step) {
      case AlignmentStep.fetchingRaw:
        return _buildProgressStep(
          context,
          'Fetching the default trip...',
          'Loading the recorded GPS trail for this route',
        );
      case AlignmentStep.simplifying:
        return _buildProgressStep(
          context,
          'Sanitizing & Simplifying...',
          'Removing duplicates (<10m) and applying RDP downsampling',
        );
      case AlignmentStep.snapping:
        final progress = provider.totalBatches > 0
            ? 'Batch ${provider.currentBatch} of ${provider.totalBatches}'
            : 'Connecting to Google Roads API...';
        return _buildProgressStep(
          context,
          'Snapping to Roads via Google API...',
          progress,
        );
      case AlignmentStep.preview:
        return _buildSummaryCard(context, provider);
      case AlignmentStep.saving:
        return _buildProgressStep(
          context,
          'Saving Road Alignment...',
          'Writing snapped polyline and coordinates to database',
        );
      case AlignmentStep.saved:
        return _buildSuccessCard(context);
      case AlignmentStep.error:
        return _buildErrorCard(context, provider);
      case AlignmentStep.idle:
        return const SizedBox.shrink();
    }
  }

  Widget _buildProgressStep(
    BuildContext context,
    String title,
    String subtitle,
  ) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 32),
      child: Column(
        children: [
          const CircularProgressIndicator(),
          const SizedBox(height: 20),
          Text(
            title,
            style: theme.textTheme.bodyLarge?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryCard(
    BuildContext context,
    RouteAlignmentProvider provider,
  ) {
    final summary = provider.summary;
    if (summary == null) return const SizedBox.shrink();
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: theme.colorScheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            children: [
              _buildMetricRow(
                context,
                label: 'Raw GPS Points',
                value: '${summary.rawCount} pts',
                icon: Icons.gps_fixed_rounded,
              ),
              const Divider(height: 20),
              _buildMetricRow(
                context,
                label: 'Sanitized Anchor Points',
                value:
                    '${summary.simplifiedCount} pts (-${summary.reductionPercentage.toStringAsFixed(0)}%)',
                icon: Icons.filter_alt_rounded,
                valueColor: Colors.orange.shade700,
              ),
              const Divider(height: 20),
              _buildMetricRow(
                context,
                label: 'Snapped Road Points',
                value: '${summary.snappedCount} road pts',
                icon: Icons.check_circle_rounded,
                valueColor: Colors.green.shade700,
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        // Polyline preview snippet
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: theme.colorScheme.surfaceContainerLow,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: theme.colorScheme.outlineVariant),
          ),
          child: Row(
            children: [
              const Icon(Icons.code_rounded, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  summary.encodedPolyline,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontFamily: 'monospace',
                  ),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.copy_rounded, size: 18),
                tooltip: 'Copy Encoded Polyline',
                onPressed: () {
                  Clipboard.setData(
                    ClipboardData(text: summary.encodedPolyline),
                  );
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Polyline copied to clipboard'),
                      duration: Duration(seconds: 2),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        // Action buttons
        ElevatedButton.icon(
          onPressed: () => provider.saveAlignment(),
          icon: const Icon(Icons.save_rounded),
          label: const Text('Save to Database'),
          style: ElevatedButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: 14),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        ),
        const SizedBox(height: 8),
        TextButton(
          onPressed: () => provider.startAlignment(route),
          child: const Text('Re-run Alignment'),
        ),
      ],
    );
  }

  Widget _buildMetricRow(
    BuildContext context, {
    required String label,
    required String value,
    required IconData icon,
    Color? valueColor,
  }) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Icon(icon, size: 20, color: theme.colorScheme.primary),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            label,
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        Text(
          value,
          style: theme.textTheme.bodyMedium?.copyWith(
            fontWeight: FontWeight.bold,
            color: valueColor,
          ),
        ),
      ],
    );
  }

  Widget _buildSuccessCard(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 24),
      child: Column(
        children: [
          const Icon(Icons.check_circle_rounded, color: Colors.green, size: 56),
          const SizedBox(height: 16),
          Text(
            'Road Alignment Saved!',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'The road-aligned polyline has been stored in the database.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 24),
          ElevatedButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Done'),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorCard(
    BuildContext context,
    RouteAlignmentProvider provider,
  ) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 20),
      child: Column(
        children: [
          const Icon(Icons.error_outline_rounded, color: Colors.red, size: 48),
          const SizedBox(height: 12),
          Text(
            'Alignment Failed',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.bold,
              color: Colors.red.shade800,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            provider.errorMessage ?? 'An unexpected error occurred.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 20),
          // Theme buttons are full width; Expanded keeps them side by side.
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Cancel'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: () => provider.startAlignment(route),
                  icon: const Icon(Icons.refresh_rounded),
                  label: const Text('Retry'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
