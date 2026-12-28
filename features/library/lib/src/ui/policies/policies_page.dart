import 'package:icue_ui/icue_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:school_library/school_library.dart';
import 'package:school_library/src/ui/policies/widgets/policies_table.dart';
import 'package:school_library/src/ui/policies/widgets/policy_card.dart';
import 'package:school_library/src/ui/policies/widgets/policy_dialog.dart';
import 'package:school_library/src/ui/policies/widgets/policy_empty_states.dart';
import 'package:school_library/src/ui/routing/library_destinations.dart';
import 'package:school_library/src/ui/routing/library_tab_bar.dart';
import 'package:school_library/src/ui/shared/library_filter.dart';

/// Borrowing policies per library and member category (FRS 11.8).
class PoliciesPage extends StatefulWidget {
  const PoliciesPage({super.key});

  @override
  State<PoliciesPage> createState() => _PoliciesPageState();
}

class _PoliciesPageState extends State<PoliciesPage> {
  /// The phone layout's Library filter; the wide table has its own.
  String? _libraryId;

  Future<void> _toggle(
    BuildContext context,
    LibraryProvider libraryProvider,
    LibraryPolicy policy,
  ) async {
    final verb = policy.active ? 'Deactivate' : 'Activate';
    final confirmed = await IcueDialog.confirm(
      context,
      title: '$verb policy?',
      message: '$verb "${policy.name}"?',
      confirmLabel: verb,
      destructive: policy.active,
    );
    if (!confirmed || !context.mounted) return;
    if (!await libraryProvider.setPolicyActive(
          policy.id,
          active: !policy.active,
        ) &&
        context.mounted) {
      IcueToast.error(
        context,
        libraryProvider.errorMessage ?? 'Could not save. Please try again.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final libraryProvider = context.watch<LibraryProvider>();
    final allPolicies = libraryProvider.policies;
    final shownPolicies = [
      for (final policy in allPolicies)
        if (_libraryId == null || policy.libraryId == _libraryId) policy,
    ];
    final isWide = context.isWide;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Borrowing Policies'),

        bottom: const LibraryTabBar(
          tabs: librarySettingsTabs,
          activePath: LibraryRoutes.libraryPolicies,
        ),
      ),
      floatingActionButton: isWide
          ? null
          : FloatingActionButton.extended(
              onPressed: () => PolicyDialog.show(context),
              icon: const Icon(Icons.add_rounded),
              label: const Text('Policy'),
            ),
      body: libraryProvider.isLoading && allPolicies.isEmpty
          ? const IcueSkeletonCardList()
          : allPolicies.isEmpty
          ? PolicyInitialEmptyState(
              onAddDefault: () async {
                if (!await libraryProvider.seedDefaultPolicies() &&
                    context.mounted) {
                  IcueToast.error(
                    context,
                    libraryProvider.errorMessage ??
                        'Could not save. Please try again.',
                  );
                }
              },
            )
          : isWide
          ? Padding(
              padding: const EdgeInsets.all(16),
              child: PoliciesTable(
                policies: allPolicies,
                onToggleActive: (policy) =>
                    _toggle(context, libraryProvider, policy),
              ),
            )
          : Column(
              children: [
                LibraryFilterDropdown(
                  libraries: libraryProvider.libraries,
                  value: _libraryId,
                  onChanged: (value) => setState(() => _libraryId = value),
                ),
                Expanded(
                  child: RefreshIndicator(
                    onRefresh: () => libraryProvider.loadMasters(),
                    child: IcueAdaptiveCardList(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      itemCount: shownPolicies.length,
                      itemBuilder: (context, index) {
                        final policy = shownPolicies[index];
                        return PolicyCard(
                          policy: policy,
                          scope: libraryProvider.policyScope(policy),
                          libraryName:
                              libraryProvider.library(policy.libraryId)?.name ??
                              policy.libraryId,
                          onTap: () =>
                              PolicyDialog.show(context, policy: policy),
                          onToggleActive: () =>
                              _toggle(context, libraryProvider, policy),
                        );
                      },
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}
