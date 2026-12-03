import 'package:material_ui/material_ui.dart';

class ExamDropdownField<T> extends StatelessWidget {
  const ExamDropdownField({
    super.key,
    required this.label,
    this.value,
    required this.hint,
    required this.items,
    required this.onChanged,
    this.selectedItemBuilder,
    this.isEnabled = true,
  });

  final String label;
  final T? value;
  final String hint;
  final List<DropdownMenuItem<T>> items;
  final void Function(T?) onChanged;
  final List<Widget> Function(BuildContext)? selectedItemBuilder;
  final bool isEnabled;

  @override
  Widget build(BuildContext context) {
    final hasValue = value != null && items.any((i) => i.value == value);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: isEnabled
                ? const Color(0xFF334155)
                : const Color(0xFF94A3B8),
          ),
        ),
        const SizedBox(height: 8),
        Container(
          height: 48,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: isEnabled ? Colors.white : const Color(0xFFF8FAFC),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: isEnabled
                  ? const Color(0xFFCBD5E1)
                  : const Color(0xFFE2E8F0),
            ),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<T>(
              value: hasValue ? value : null,
              selectedItemBuilder: selectedItemBuilder,
              menuMaxHeight: 350,
              isExpanded: true,
              icon: Icon(
                Icons.keyboard_arrow_down_rounded,
                color: isEnabled
                    ? const Color(0xFF475569)
                    : const Color(0xFF94A3B8),
                size: 20,
              ),
              hint: Text(
                hint,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 14,
                  color: isEnabled
                      ? const Color(0xFF475569)
                      : const Color(0xFF94A3B8),
                  fontWeight: FontWeight.w400,
                ),
              ),
              style: const TextStyle(
                fontSize: 14,
                color: Color(0xFF0F172A),
                fontWeight: FontWeight.w400,
              ),
              dropdownColor: Colors.white,
              borderRadius: BorderRadius.circular(10),
              items: isEnabled ? items : null,
              onChanged: isEnabled ? onChanged : null,
            ),
          ),
        ),
      ],
    );
  }
}
