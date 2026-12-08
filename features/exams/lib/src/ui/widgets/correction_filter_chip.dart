import 'package:material_ui/material_ui.dart';

enum CorrectionFilterStatus { pending, approved, rejected }

class CorrectionFilterChip extends StatelessWidget {
  const CorrectionFilterChip({
    super.key,
    required this.label,
    required this.filter,
    required this.color,
    required this.selectedFilter,
    required this.onFilterChanged,
  });

  final String label;
  final CorrectionFilterStatus filter;
  final Color color;
  final CorrectionFilterStatus selectedFilter;
  final void Function(CorrectionFilterStatus) onFilterChanged;

  @override
  Widget build(BuildContext context) {
    final isSelected = selectedFilter == filter;

    return ChoiceChip(
      showCheckmark: false,
      label: Text(label),
      selected: isSelected,
      onSelected: (_) => onFilterChanged(filter),
      selectedColor: color.withValues(alpha: 0.15),
      backgroundColor: Colors.white,
      labelStyle: TextStyle(
        color: isSelected ? color : const Color(0xFF64748B),
        fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
        fontSize: 13,
      ),
      side: BorderSide(
        color: isSelected ? color : const Color(0xFFCBD5E1),
        width: isSelected ? 1.5 : 1,
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    );
  }
}
