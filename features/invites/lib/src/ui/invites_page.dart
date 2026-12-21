import 'package:flutter/scheduler.dart';
import 'package:icue_ui/icue_ui.dart';
import 'package:invites/src/providers/invites_provider.dart';
import 'package:invites/src/ui/widgets/invite_list.dart';
import 'package:invites/src/ui/widgets/new_invite_form.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class InvitesPage extends StatefulWidget {
  const InvitesPage({super.key});

  @override
  State<InvitesPage> createState() => _InvitesPageState();
}

class _InvitesPageState extends State<InvitesPage>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(length: 2, vsync: this);

  @override
  void initState() {
    super.initState();
    SchedulerBinding.instance.addPostFrameCallback(
      (_) => context.read<InvitesProvider>().load(),
    );
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Manage Invites'),
      bottom: TabBar(
        controller: _tabs,
        labelColor: Colors.white,
        unselectedLabelColor: Colors.white70,
        indicatorColor: Colors.white,
        indicatorWeight: 3,
        indicatorSize: TabBarIndicatorSize.tab,
        dividerColor: Colors.transparent,
        tabs: const [
          Tab(text: 'Invites'),
          Tab(text: 'New Invite'),
        ],
      ),
    ),
    body: SafeArea(
      top: false,
      child: TabBarView(
        controller: _tabs,
        children: [
          const InviteList(),
          NewInviteForm(
            onSent: () {
              final refreshed =
                  context.read<InvitesProvider>().errorMessage == null;
              IcueToast.success(
                context,
                refreshed
                    ? 'Invite sent.'
                    : 'Invite sent. Pull down to refresh the list.',
              );
              _tabs.animateTo(0);
            },
          ),
        ],
      ),
    ),
  );
}
