import 'dart:async';

import 'package:auth/auth.dart';
import 'package:collection/collection.dart';
import 'package:home_assignments/src/providers/home_assignment_provider.dart';
import 'package:home_assignments/src/ui/create_home_assignment_page.dart';
import 'package:home_assignments/src/ui/widgets/class_filter_option.dart';
import 'package:home_assignments/src/ui/widgets/home_assignment_card.dart';
import 'package:home_assignments/src/ui/widgets/home_assignment_filter_header.dart';
import 'package:icue_ui/icue_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class HomeAssignmentsPage extends StatefulWidget {
  const HomeAssignmentsPage({super.key});

  @override
  State<HomeAssignmentsPage> createState() => _HomeAssignmentsPageState();
}

class _HomeAssignmentsPageState extends State<HomeAssignmentsPage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _initAndFetch();
    });
  }

  void _initAndFetch() {
    final provider = context.read<HomeAssignmentProvider>();
    final availableClasses = _getAvailableClasses();

    if (availableClasses.isNotEmpty) {
      if (provider.selectedClassId == null) {
        final first = availableClasses.first;
        provider.setFilter(
          classId: first.classId,
          standard: first.standard,
          section: first.sections.firstOrNull,
        );
      }
    }

    provider.getHomeAssignments(context: context);
  }

  List<ClassFilterOption> _getAvailableClasses() {
    final user = context.read<AuthProvider>().user;
    final authProvider = context.read<AuthProvider>();
    final Map<int, ClassFilterOption> map = {};

    if (user?.classes is List && (user!.classes as List).isNotEmpty) {
      for (final c in user.classes as List) {
        if (c is UserClass && c.classId != 0) {
          if (!map.containsKey(c.classId)) {
            map[c.classId] = ClassFilterOption(
              classId: c.classId,
              standard: c.standard,
              sections: List<String>.from(c.sections),
            );
          } else {
            final existing = map[c.classId]!;
            for (final sec in c.sections) {
              if (!existing.sections.contains(sec)) {
                existing.sections.add(sec);
              }
            }
          }
        }
      }
    }

    if (map.isEmpty && authProvider.assignedEntityClasses.isNotEmpty) {
      for (final c in authProvider.assignedEntityClasses) {
        if (c.classId != 0) {
          map[c.classId] = ClassFilterOption(
            classId: c.classId,
            standard: c.standard,
            sections: List<String>.from(c.sections),
          );
        }
      }
    }

    return map.values.toList();
  }

  Future<void> _openCreatePage() async {
    final provider = context.read<HomeAssignmentProvider>();
    final result = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => CreateHomeAssignmentPage(
          initialClassId: provider.selectedClassId,
          initialSection: provider.selectedSection,
        ),
      ),
    );

    if (result == true && mounted) {
      unawaited(provider.getHomeAssignments(context: context));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final availableClasses = _getAvailableClasses();

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(title: const Text('Home Assignments')),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: theme.primaryColor,
        foregroundColor: Colors.white,
        elevation: 3,
        onPressed: _openCreatePage,
        icon: const Icon(Icons.add_rounded, color: Colors.white),
        label: const Text(
          'New Homework',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w700,
            fontSize: 14,
          ),
        ),
      ),
      body: Consumer<HomeAssignmentProvider>(
        builder: (context, provider, _) {
          final selectedClassObj = availableClasses.firstWhereOrNull(
            (c) => c.classId == provider.selectedClassId,
          );
          final availableSections = selectedClassObj?.sections ?? [];

          return Column(
            children: [
              // Sleek Filter Header (Class, Section, Date)
              HomeAssignmentFilterHeader(
                theme: theme,
                provider: provider,
                availableClasses: availableClasses,
                availableSections: availableSections,
              ),

              // Homework Content List
              Expanded(
                child: provider.loading
                    ? Center(
                        child: CircularProgressIndicator(
                          color: theme.primaryColor,
                        ),
                      )
                    : RefreshIndicator(
                        color: theme.primaryColor,
                        onRefresh: () => provider.getHomeAssignments(
                          context: context,
                          isRefresh: true,
                        ),
                        child: provider.assignments.isEmpty
                            ? ListView(
                                physics: const AlwaysScrollableScrollPhysics(),
                                children: const [
                                  SizedBox(height: 80),
                                  IcueEmptyState(
                                    icon: Icons.inbox_outlined,
                                    title: 'No Home Assignments found for selected date and class.',
                                  ),
                                ],
                              )
                            : ListView.separated(
                                padding: const EdgeInsets.fromLTRB(
                                  16,
                                  16,
                                  16,
                                  88,
                                ),
                                itemCount: provider.assignments.length,
                                separatorBuilder: (_, _) =>
                                    const SizedBox(height: 14),
                                itemBuilder: (context, index) {
                                  final item = provider.assignments[index];
                                  return HomeAssignmentCard(
                                    theme: theme,
                                    item: item,
                                    cachedImages: provider.cachedDocumentImages,
                                  );
                                },
                              ),
                      ),
              ),
            ],
          );
        },
      ),
    );
  }
}
