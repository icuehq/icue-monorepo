import 'package:material_ui/material_ui.dart';

class LeaveHalfDayToggle extends StatelessWidget {
  const LeaveHalfDayToggle({
    super.key,
    required this.isHalfDay,
    required this.onChanged,
  });

  final bool isHalfDay;
  final void Function(bool) onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          const Row(
            children: [
              Icon(Icons.timelapse_rounded, size: 20, color: Color(0xFFD97706)),
              SizedBox(width: 10),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Half Day Leave',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                  Text(
                    'Apply for 0.5 day only',
                    style: TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                  ),
                ],
              ),
            ],
          ),
          Switch.adaptive(
            value: isHalfDay,
            activeTrackColor: const Color(0xFF0284C7),
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}
