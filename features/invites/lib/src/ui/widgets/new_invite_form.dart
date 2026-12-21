import 'package:auth/auth.dart';
import 'package:flutter/services.dart';
import 'package:icue_ui/icue_ui.dart';
import 'package:invites/src/models/invite.dart';
import 'package:invites/src/providers/invites_provider.dart';
import 'package:invites/src/ui/widgets/guests_editor.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class NewInviteForm extends StatefulWidget {
  const NewInviteForm({required this.onSent, super.key});

  final VoidCallback onSent;

  @override
  State<NewInviteForm> createState() => _NewInviteFormState();
}

class _NewInviteFormState extends State<NewInviteForm>
    with AutomaticKeepAliveClientMixin {
  final _formKey = GlobalKey<FormState>();
  final _date = TextEditingController();
  final _time = TextEditingController(); // stored 24-hour `HH:mm`
  final _timeDisplay = TextEditingController();
  final _venue = TextEditingController();
  final _note = TextEditingController();
  final _inviterName = TextEditingController();
  final _inviterRole = TextEditingController();
  final _inviterMobile = TextEditingController();
  final _guests = <Invitee>[];
  final _guestsEditor = GlobalKey<GuestsEditorState>();
  String? _visitorType;
  String? _inviteType;
  String? _guestError;
  bool _sending = false;

  // A half-filled invite survives a switch to the list tab.
  @override
  bool get wantKeepAlive => true;

  @override
  void dispose() {
    for (final controller in [
      _date,
      _time,
      _timeDisplay,
      _venue,
      _note,
      _inviterName,
      _inviterRole,
      _inviterMobile,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  static String? _required(String? value) =>
      value == null || value.trim().isEmpty ? 'Required' : null;

  Future<void> _selectVisitorType(String? value) async {
    setState(() {
      _visitorType = value;
      _inviteType = null;
    });
    if (value == null) return;
    final error = await context.read<InvitesProvider>().loadPurposeTypes(value);
    if (error != null && mounted) IcueToast.error(context, error);
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.now(),
    );
    if (picked == null) return;
    // Stored as 24-hour `HH:mm`, as the server does.
    _time.text =
        '${picked.hour.toString().padLeft(2, '0')}:'
        '${picked.minute.toString().padLeft(2, '0')}';
    _timeDisplay.text = _time.text.toDisplayTime();
  }

  Future<void> _send() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final formOk = _formKey.currentState!.validate();
    // A guest typed but not yet added is included.
    final guestOk = _guestsEditor.currentState?.commitPending() ?? true;
    if (_guests.isEmpty) setState(() => _guestError = 'Add at least one guest');
    if (!formOk || !guestOk || _guests.isEmpty) return;
    final provider = context.read<InvitesProvider>();
    final roleIds = context.read<AuthProvider>().roleIds;
    setState(() => _sending = true);
    final sent = await provider.send(
      NewInvite(
        visitorType: _visitorType!,
        inviteType: _inviteType!,
        eventDate: _date.text.toDateOrNull()!.toUsDate(),
        eventTime: _time.text,
        venue: _venue.text.trim(),
        note: _note.text.trim(),
        invitedBy: _inviterName.text.trim(),
        inviterRole: _inviterRole.text.trim(),
        inviterMobile: _inviterMobile.text.trim(),
        inviterRoleId: roleIds.firstOrNull ?? 0,
        invitees: List.of(_guests),
      ),
    );
    if (!mounted) return;
    setState(() => _sending = false);
    if (!sent) {
      IcueToast.error(
        context,
        provider.errorMessage ?? 'Could not send invite.',
      );
      return;
    }
    for (final controller in [_date, _time, _timeDisplay, _venue, _note]) {
      controller.clear();
    }
    setState(() {
      _visitorType = null;
      _inviteType = null;
      _guests.clear();
    });
    widget.onSent();
  }

  List<DropdownMenuItem<String>> _items(List<String> values) => [
    for (final value in values)
      DropdownMenuItem(value: value, child: Text(value)),
  ];

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final provider = context.watch<InvitesProvider>();
    const gap = SizedBox(height: 16);
    return IcueLoadingOverlay(
      message: _sending ? 'Sending invite…' : null,
      child: Form(
        key: _formKey,
        // Not a ListView: it drops off-screen fields, which then go unchecked.
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const _Heading('Invite details', Icons.event_rounded),
              ...[
                IcueDropdown<String>(
                  label: 'Visitor Type *',
                  icon: Icons.groups_outlined,
                  value: _visitorType,
                  items: _items(provider.visitorTypes),
                  onChanged: _selectVisitorType,
                  validator: _required,
                ),
                gap,
                IcueDropdown<String>(
                  label: 'Invite Type *',
                  icon: Icons.category_outlined,
                  value: _inviteType,
                  items: _items(provider.purposeTypes),
                  helperText: _visitorType == null
                      ? 'Select a visitor type first'
                      : null,
                  onChanged: _visitorType == null
                      ? null
                      : (value) => setState(() => _inviteType = value),
                  validator: _required,
                ),
                const SizedBox(height: 24),
                GuestsEditor(
                  key: _guestsEditor,
                  guests: _guests,
                  error: _guestError,
                  onAdd: (guest) => setState(() {
                    _guests.add(guest);
                    _guestError = null;
                  }),
                  onRemove: (index) => setState(() => _guests.removeAt(index)),
                ),
                const SizedBox(height: 24),
                IcueTextField(
                  controller: _venue,
                  label: 'Venue *',
                  icon: Icons.place_outlined,
                  validator: _required,
                ),
                gap,
                IcueTextField(
                  controller: _note,
                  label: 'Note',
                  minLines: 3,
                  maxLines: 5,
                ),
              ],
              const SizedBox(height: 24),
              const _Heading('Schedule date & time', Icons.schedule_rounded),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: IcueDateField(
                      controller: _date,
                      label: 'Date *',
                      firstDate: DateTime.now(),
                      lastDate: DateTime.now().add(const Duration(days: 365)),
                      validator: _required,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: IcueTextField(
                      controller: _timeDisplay,
                      label: 'Time *',
                      hintText: '04:30 PM',
                      icon: Icons.schedule_rounded,
                      readOnly: true,
                      onTap: _pickTime,
                      validator: _required,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              const _Heading(
                'Invitor',
                Icons.badge_outlined,
                subtitle: 'Who is hosting this event.',
              ),
              ...[
                IcueTextField(
                  controller: _inviterName,
                  label: 'Invitor Name',
                  icon: Icons.person_outline_rounded,
                  textCapitalization: TextCapitalization.words,
                ),
                gap,
                IcueTextField(
                  controller: _inviterRole,
                  label: 'Invitor Role',
                  icon: Icons.work_outline_rounded,
                ),
                gap,
                IcueTextField(
                  controller: _inviterMobile,
                  label: 'Invitor Mobile',
                  icon: Icons.phone_outlined,
                  keyboardType: TextInputType.phone,
                  maxLength: 10,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  validator: (value) => value == null || value.isEmpty
                      ? null
                      : IndianPhoneValidator.validate(value),
                ),
              ],
              const SizedBox(height: 24),
              IcueButton(
                label: 'Send Invite',
                leadingIcon: Icons.send_rounded,
                isLoading: provider.isLoading,
                onPressed: _send,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.title, this.icon, {this.subtitle});

  final String title;
  final IconData icon;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 24, color: theme.colorScheme.primary),
              const SizedBox(width: 8),
              Text(
                title,
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          if (subtitle != null)
            Text(
              subtitle!,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
        ],
      ),
    );
  }
}
