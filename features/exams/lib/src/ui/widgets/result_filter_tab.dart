import 'package:material_ui/material_ui.dart';

class ResultFilterTab extends StatelessWidget {
  const ResultFilterTab({
    super.key,
    required this.title,
    required this.count,
    required this.filterValue,
    required this.theme,
    this.highlightColor,
    required this.statusFilter,
    required this.selectStatusFilter,
  });

  final String title;
  final int count;
  final String filterValue;
  final ThemeData theme;
  final Color? highlightColor;
  final String statusFilter;
  final void Function(String) selectStatusFilter;

  @override
  Widget build(BuildContext context) {
    final isSelected = statusFilter == filterValue;
    final color = highlightColor ?? theme.primaryColor;

    return Expanded(
      child: InkWell(
        onTap: () => selectStatusFilter(filterValue),
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: isSelected ? color : Colors.white,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: isSelected ? color : const Color(0xFFE2E8F0),
            ),
            boxShadow: isSelected
                ? [
                    BoxShadow(
                      color: color.withValues(alpha: 0.2),
                      blurRadius: 4,
                      offset: const Offset(0, 2),
                    ),
                  ]
                : null,
          ),
          child: Column(
            children: [
              Text(
                title,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                  color: isSelected ? Colors.white : const Color(0xFF64748B),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                '$count',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: isSelected ? Colors.white : const Color(0xFF0F172A),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
