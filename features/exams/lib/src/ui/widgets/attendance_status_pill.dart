import 'package:material_ui/material_ui.dart';

class AttendanceStatusPill extends StatelessWidget {
  const AttendanceStatusPill({
    super.key,
    required this.label,
    required this.isActive,
    required this.activeBgColor,
    required this.activeTextColor,
    required this.activeBorderColor,
    required this.onTap,
    this.isDisabled = false,
  });

  final String label;
  final bool isActive;
  final Color activeBgColor;
  final Color activeTextColor;
  final Color activeBorderColor;
  final void Function() onTap;
  final bool isDisabled;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Opacity(
        opacity: isDisabled ? 0.55 : 1.0,
        child: InkWell(
          onTap: isDisabled ? null : onTap,
          borderRadius: BorderRadius.circular(8),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            height: 34,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: isActive ? activeBgColor : const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: isActive ? activeBorderColor : const Color(0xFFE2E8F0),
                width: isActive ? 1.5 : 1,
              ),
            ),
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
                color: isActive ? activeTextColor : const Color(0xFF64748B),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
