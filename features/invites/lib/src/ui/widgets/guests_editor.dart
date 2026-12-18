import 'package:auth/auth.dart';
import 'package:flutter/services.dart';
import 'package:icue_ui/icue_ui.dart';
import 'package:invites/src/models/invite.dart';
import 'package:material_ui/material_ui.dart';

/// Adds guests one at a time and lists them; the parent owns the list.
class GuestsEditor extends StatefulWidget {
  const GuestsEditor({
    required this.guests,
    required this.onAdd,
    required this.onRemove,
    this.error,
    super.key,
  });

  final List<Invitee> guests;
  final ValueChanged<Invitee> onAdd;
  final ValueChanged<int> onRemove;

  /// Shown when the form is submitted without any guest.
  final String? error;

  @override
  State<GuestsEditor> createState() => GuestsEditorState();
}

class GuestsEditorState extends State<GuestsEditor> {
  final _name = TextEditingController();
  final _mobile = TextEditingController();
  String? _nameError;
  String? _mobileError;

  @override
  void dispose() {
    _name.dispose();
    _mobile.dispose();
    super.dispose();
  }

  /// Adds a guest typed but not yet added. True when nothing was pending or it
  /// was added; false when the pending entry is invalid (errors are shown).
  bool commitPending() =>
      (_name.text.trim().isEmpty && _mobile.text.trim().isEmpty) || _add();

  bool _add() {
    final name = _name.text.trim();
    final mobile = _mobile.text.trim();
    setState(() {
      _nameError = name.isEmpty ? 'Enter the guest name' : null;
      _mobileError =
          IndianPhoneValidator.validate(mobile) ??
          (widget.guests.any((guest) => guest.mobile == mobile)
              ? 'This number is already added'
              : null);
    });
    if (_nameError != null || _mobileError != null) return false;
    widget.onAdd(Invitee(name: name, mobile: mobile));
    _name.clear();
    _mobile.clear();
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.group_outlined, size: 24, color: scheme.primary),
            const SizedBox(width: 8),
            Text(
              'Guest details',
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(width: 8),
            if (widget.guests.isNotEmpty)
              IcueStatusPill(
                label: '${widget.guests.length}',
                color: scheme.primary,
                compact: true,
              ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          'Add everyone invited to this event.',
          style: theme.textTheme.bodySmall?.copyWith(
            color: scheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 12),
        for (final (index, guest) in widget.guests.indexed)
          Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.only(left: 12),
            decoration: BoxDecoration(
              color: scheme.surfaceContainerHighest.withValues(alpha: 0.5),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 16,
                  backgroundColor: scheme.primary.withValues(alpha: 0.1),
                  child: Text(
                    guest.name.characters.first.toUpperCase(),
                    style: TextStyle(color: scheme.primary),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(guest.name),
                      Text(
                        guest.mobile,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Remove ${guest.name}',
                  icon: const Icon(Icons.close_rounded),
                  onPressed: () => widget.onRemove(index),
                ),
              ],
            ),
          ),
        if (widget.error != null && widget.guests.isEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              widget.error!,
              style: theme.textTheme.bodySmall?.copyWith(color: scheme.error),
            ),
          ),
        IcueTextField(
          controller: _name,
          label: 'Guest name',
          icon: Icons.person_outline_rounded,
          textCapitalization: TextCapitalization.words,
          textInputAction: TextInputAction.next,
          errorText: _nameError,
        ),
        const SizedBox(height: 12),
        IcueTextField(
          controller: _mobile,
          label: 'Guest mobile number',
          icon: Icons.phone_outlined,
          keyboardType: TextInputType.phone,
          textInputAction: TextInputAction.done,
          maxLength: 10,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          errorText: _mobileError,
          onFieldSubmitted: (_) => _add(),
        ),
        const SizedBox(height: 4),
        IcueButton(
          label: 'Add another guest',
          leadingIcon: Icons.person_add_alt_1_rounded,
          variant: IcueButtonVariant.secondary,
          isFullWidth: true,
          onPressed: _add,
        ),
      ],
    );
  }
}
