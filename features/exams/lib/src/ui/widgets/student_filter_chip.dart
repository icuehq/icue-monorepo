import 'package:material_ui/material_ui.dart';

class StudentFilterChip extends StatelessWidget {
  const StudentFilterChip({
    super.key,
    required this.filterKey,
    required this.label,
    required this.filterStatus,
    required this.selectFilter,
  });

  final String filterKey;
  final String label;
  final String filterStatus;
  final void Function(String) selectFilter;

  @override
  Widget build(BuildContext context) {
    final isSelected = filterStatus == filterKey;
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: InkWell(
        onTap: () => selectFilter(filterKey),
        borderRadius: BorderRadius.circular(20),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: isSelected ? theme.primaryColor : const Color(0xFFF1F5F9),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: isSelected ? theme.primaryColor : const Color(0xFFCBD5E1),
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
              color: isSelected ? Colors.white : const Color(0xFF475569),
            ),
          ),
        ),
      ),
    );
  }
}
