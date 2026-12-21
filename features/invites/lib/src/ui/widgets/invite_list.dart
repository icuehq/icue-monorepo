import 'package:icue_ui/icue_ui.dart';
import 'package:invites/src/models/invite.dart';
import 'package:invites/src/providers/invites_provider.dart';
import 'package:invites/src/ui/widgets/preview_pass_button.dart';
import 'package:invites/src/ui/widgets/share_pass_button.dart';
import 'package:invites/src/ui/widgets/visitor_pass.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Loads the invites and says so when that fails.
Future<void> loadInvites(BuildContext context) async {
  final provider = context.read<InvitesProvider>();
  await provider.load();
  final error = provider.errorMessage;
  if (error != null && context.mounted) IcueToast.error(context, error);
}

class InviteList extends StatelessWidget {
  const InviteList({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<InvitesProvider>();
    final invites = provider.invites;
    if (provider.isLoading && invites.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    return RefreshIndicator(
      onRefresh: () => loadInvites(context),
      child: invites.isEmpty
          ? ListView(
              children: [
                IcueEmptyState(
                  icon: Icons.mail_outline_rounded,
                  title: provider.errorMessage == null
                      ? 'No invites yet'
                      : 'Could not load invites',
                  message: provider.errorMessage,
                ),
              ],
            )
          : ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: invites.length,
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemBuilder: (_, index) => _InviteCard(invites[index]),
            ),
    );
  }
}

class _InviteCard extends StatelessWidget {
  const _InviteCard(this.invite);

  final Invite invite;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    return Card(
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: theme.colorScheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    invite.inviteType,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                IcueStatusPill(
                  label: invite.visitorType,
                  color: theme.colorScheme.primary,
                  compact: true,
                ),
              ],
            ),
            const SizedBox(height: 10),
            _Line(
              Icons.event_rounded,
              '${inviteDay(invite.eventDate)} · '
              '${invite.eventTime.toDisplayTime()}',
            ),
            _Line(Icons.place_outlined, invite.venue),
            if (invite.invitedBy.isNotEmpty)
              _Line(
                Icons.badge_outlined,
                '${invite.invitedBy}'
                '${invite.inviterRole.isEmpty ? '' : ' (${invite.inviterRole})'}',
              ),
            const SizedBox(height: 6),
            for (final invitee in invite.invitees)
              Container(
                margin: const EdgeInsets.only(top: 8),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerHighest.withValues(
                    alpha: 0.5,
                  ),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    Icon(Icons.person_outline_rounded, size: 20, color: muted),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(invitee.name),
                          Text(
                            invitee.mobile,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (invitee.isActive && invitee.passcode.isNotEmpty) ...[
                      PreviewPassButton(invite: invite, invitee: invitee),
                      SharePassButton(invite: invite, invitee: invitee),
                    ],
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line(this.icon, this.text);

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 4),
    child: Row(
      children: [
        Icon(
          icon,
          size: 16,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
        const SizedBox(width: 8),
        Expanded(child: Text(text)),
      ],
    ),
  );
}
