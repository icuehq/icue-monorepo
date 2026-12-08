import 'dart:async';

import 'package:collection/collection.dart';
import 'package:home_assignments/src/providers/home_assignment_provider.dart';
import 'package:home_assignments/src/ui/widgets/class_filter_option.dart';
import 'package:icue_ui/icue_ui.dart';
import 'package:material_ui/material_ui.dart';

class HomeAssignmentFilterHeader extends StatelessWidget {
  const HomeAssignmentFilterHeader({
    super.key,
    required this.theme,
    required this.provider,
    required this.availableClasses,
    required this.availableSections,
  });

  final ThemeData theme;
  final HomeAssignmentProvider provider;
  final List<ClassFilterOption> availableClasses;
  final List<String> availableSections;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final isToday =
        provider.selectedDate.year == now.year &&
        provider.selectedDate.month == now.month &&
        provider.selectedDate.day == now.day;

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      decoration: BoxDecoration(
        color: Colors.white,
        border: const Border(bottom: BorderSide(color: Color(0xFFE2E8F0))),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        children: [
          // Class & Section Row
          Row(
            children: [
              // Class dropdown
              Expanded(
                flex: 3,
                child: Container(
                  height: 44,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFCBD5E1)),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.school_outlined,
                        size: 18,
                        color: theme.primaryColor,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<int>(
                            isExpanded: true,
                            value: provider.selectedClassId,
                            hint: const Text(
                              'Select Class',
                              style: TextStyle(
                                fontSize: 13,
                                color: Color(0xFF64748B),
                              ),
                            ),
                            icon: const Icon(
                              Icons.keyboard_arrow_down_rounded,
                              size: 20,
                              color: Color(0xFF64748B),
                            ),
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF1E293B),
                            ),
                            items: availableClasses.map((c) {
                              return DropdownMenuItem<int>(
                                value: c.classId,
                                child: Text(c.standard),
                              );
                            }).toList(),
                            onChanged: (val) {
                              if (val != null) {
                                final match = availableClasses.firstWhereOrNull(
                                  (c) => c.classId == val,
                                );
                                provider.setFilter(
                                  classId: val,
                                  standard: match?.standard,
                                  section: match?.sections.firstOrNull,
                                );
                                unawaited(
                                  provider.getHomeAssignments(context: context),
                                );
                              }
                            },
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(width: 10),

              // Section dropdown
              Expanded(
                flex: 2,
                child: Container(
                  height: 44,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFCBD5E1)),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.groups_outlined,
                        size: 18,
                        color: theme.primaryColor,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<String>(
                            isExpanded: true,
                            value: provider.selectedSection,
                            hint: const Text(
                              'Sec',
                              style: TextStyle(
                                fontSize: 13,
                                color: Color(0xFF64748B),
                              ),
                            ),
                            icon: const Icon(
                              Icons.keyboard_arrow_down_rounded,
                              size: 20,
                              color: Color(0xFF64748B),
                            ),
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF1E293B),
                            ),
                            items: availableSections.map((sec) {
                              return DropdownMenuItem<String>(
                                value: sec,
                                child: Text('Sec $sec'),
                              );
                            }).toList(),
                            onChanged: (val) {
                              if (val != null) {
                                provider.setFilter(section: val);
                                unawaited(
                                  provider.getHomeAssignments(context: context),
                                );
                              }
                            },
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 10),

          // Date Navigator Strip
          Container(
            height: 44,
            padding: const EdgeInsets.symmetric(horizontal: 4),
            decoration: BoxDecoration(
              color: theme.primaryColor.withValues(alpha: 0.06),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: theme.primaryColor.withValues(alpha: 0.18),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                IconButton(
                  icon: const Icon(Icons.chevron_left_rounded),
                  color: theme.primaryColor,
                  splashRadius: 20,
                  tooltip: 'Previous Day',
                  onPressed: () {
                    final prevDate = provider.selectedDate.subtract(
                      const Duration(days: 1),
                    );
                    provider.setSelectedDate(prevDate);
                    provider.getHomeAssignments(context: context);
                  },
                ),
                InkWell(
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: provider.selectedDate,
                      firstDate: DateTime(2020),
                      lastDate: DateTime.now().add(const Duration(days: 365)),
                    );
                    if (picked != null) {
                      provider.setSelectedDate(picked);
                      if (context.mounted) {
                        unawaited(
                          provider.getHomeAssignments(context: context),
                        );
                      }
                    }
                  },
                  borderRadius: BorderRadius.circular(8),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 6,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.calendar_today_rounded,
                          size: 15,
                          color: theme.primaryColor,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          provider.selectedDate.toDisplayDate(),
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: theme.primaryColorDark,
                          ),
                        ),
                        if (isToday) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: theme.primaryColor,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: const Text(
                              'Today',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (!isToday)
                      TextButton(
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          minimumSize: const Size(0, 30),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          foregroundColor: theme.primaryColor,
                        ),
                        onPressed: () {
                          provider.setSelectedDate(DateTime.now());
                          provider.getHomeAssignments(context: context);
                        },
                        child: const Text(
                          'Today',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    IconButton(
                      icon: const Icon(Icons.chevron_right_rounded),
                      color: theme.primaryColor,
                      splashRadius: 20,
                      tooltip: 'Next Day',
                      onPressed: () {
                        final nextDate = provider.selectedDate.add(
                          const Duration(days: 1),
                        );
                        provider.setSelectedDate(nextDate);
                        provider.getHomeAssignments(context: context);
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
