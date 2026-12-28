import 'package:auth/auth.dart';
import 'package:icue_firebase/icue_firebase.dart';
import 'package:icue_ui/icue_ui.dart';
import 'package:inventory/inventory.dart';
import 'package:inventory/src/ui/assets/shared/asset_ui.dart';
import 'package:inventory/src/ui/assets/shared/staff_directory.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

enum AssetAction {
  assign('Assign asset', 'inventory-asset-assign'),
  transfer('Transfer asset', 'inventory-asset-transfer'),
  giveBack('Return asset', 'inventory-asset-return'),
  condition('Update condition', 'inventory-asset-setCondition'),
  retire('Retire / dispose', 'inventory-asset-retire');

  const AssetAction(this.title, this.value);

  final String title;
  final String value;
}

/// One form for the custody and lifecycle actions of an asset (FRS 10.19).
class AssetActionDialog extends StatefulWidget {
  const AssetActionDialog({
    required this.asset,
    required this.action,
    super.key,
  });

  final InventoryAsset asset;
  final AssetAction action;

  @override
  State<AssetActionDialog> createState() => _AssetActionDialogState();
}

class _AssetActionDialogState extends State<AssetActionDialog> {
  final _form = GlobalKey<FormState>();
  final _requestId = newRequestId();
  final _expected = TextEditingController();
  final _text = TextEditingController();
  RoleUser? _person;
  List<OrgRole>? _roles;
  int? _roleId;

  /// People of [_roleId]; null while loading.
  List<RoleUser>? _people;
  String? _loadError;
  late var _condition = widget.asset.condition;
  String? _status;
  var _kind = 'retired';
  var _busy = false;

  AssetAction get _action => widget.action;
  bool get _custody =>
      _action == AssetAction.assign || _action == AssetAction.transfer;

  @override
  void initState() {
    super.initState();
    if (_custody) _loadRoles();
  }

  Future<void> _loadRoles() async {
    setState(() => _loadError = null);
    try {
      final roles = await context.read<AuthProvider>().orgRoles();
      if (mounted) setState(() => _roles = roles);
    } catch (error, stack) {
      logError(error, stack, 'Loading roles');
      if (mounted) setState(() => _loadError = 'Could not load the roles');
    }
  }

  Future<void> _chooseRole(int? roleId) async {
    if (roleId == null) return;
    setState(() {
      _roleId = roleId;
      _people = null;
      _person = null;
      _loadError = null;
    });
    try {
      final people = await context.read<AuthProvider>().orgEmployees(roleId);
      // A later choice of role wins over a slow earlier one.
      if (mounted && _roleId == roleId) setState(() => _people = people);
    } catch (error, stack) {
      logError(error, stack, 'Loading the people of a role');
      if (mounted && _roleId == roleId) {
        setState(() => _loadError = 'Could not load the people of this role');
      }
    }
  }

  @override
  void dispose() {
    for (final controller in [_expected, _text]) {
      controller.dispose();
    }
    super.dispose();
  }

  Map<String, Object?> _body() {
    String? opt(TextEditingController controller) =>
        controller.text.trim().isEmpty ? null : controller.text.trim();
    return {
      'id': widget.asset.id,
      if (_custody) ...{
        'assignee': {'type': 'staff', 'personErpId': _person!.id},
        'expectedReturn': opt(_expected),
      },
      if (_action != AssetAction.retire) 'condition': _condition,
      if (_action == AssetAction.giveBack || _action == AssetAction.condition)
        'remarks': opt(_text),
      if (_action == AssetAction.condition) 'status': _status,
      if (_action == AssetAction.retire) ...{
        'status': _kind,
        'reason': _text.text.trim(),
      },
    };
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
    await assetSubmit(
      context,
      (assetsProvider) =>
          assetsProvider.act(_action.value, _body(), requestId: _requestId),
    );
    if (mounted) setState(() => _busy = false);
  }

  Widget _roleField() {
    final roles = _roles;
    if (roles == null) {
      return _loadError == null
          ? const LinearProgressIndicator()
          : _retry(_loadRoles);
    }
    return IcueDropdown<int>(
      label: 'Role',
      value: _roleId,
      validator: (value) => value == null ? 'Choose a role' : null,
      items: [
        for (final role in roles)
          DropdownMenuItem(value: role.id, child: Text(role.name)),
      ],
      onChanged: _chooseRole,
    );
  }

  /// Search the chosen role by name; on a transfer the current holder is left out.
  Widget _personField() {
    final people = _people;
    if (people == null) {
      return _loadError == null
          ? const LinearProgressIndicator()
          : _retry(() => _chooseRole(_roleId));
    }
    final holder = widget.asset.assignedTo;
    final choices = [
      for (final person in people)
        if (holder?.type != 'staff' || person.id != holder?.personErpId) person,
    ];
    if (choices.isEmpty) return const Text('No one to choose in this role');
    return IcueSearchableAutocomplete<RoleUser>(
      // A new role starts with an empty search box.
      key: ValueKey(_roleId),
      label: _action == AssetAction.transfer ? 'Transfer to' : 'Assign to',
      hintText: 'Search by name',
      isRequired: true,
      // Typing over a chosen name must not keep the earlier person.
      validator: (text) => _person != null && text == _person!.displayName
          ? null
          : 'Choose a person from the list',
      optionsBuilder: (typed) {
        final query = typed.text.trim().toLowerCase();
        return choices.where(
          (person) => person.displayName.toLowerCase().contains(query),
        );
      },
      displayStringForOption: (person) => person.displayName,
      onSelected: (person) => _person = person,
      onCleared: () => _person = null,
    );
  }

  Widget _retry(VoidCallback onPressed) => IcueButton(
    label: '$_loadError. Try again',
    onPressed: onPressed,
    variant: IcueButtonVariant.outline,
  );

  IconData get _icon => switch (_action) {
    AssetAction.assign || AssetAction.transfer => Icons.swap_horiz_rounded,
    AssetAction.giveBack => Icons.assignment_return_outlined,
    AssetAction.condition => Icons.fact_check_outlined,
    AssetAction.retire => Icons.archive_outlined,
  };

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final asset = widget.asset;
    final holder = asset.assignedTo;
    final fields = <Widget>[
      if (_custody) ...[
        _roleField(),
        if (_roleId != null) _personField(),
        optionalDate(
          context,
          _expected,
          'Return by (optional)',
          first: now,
          last: now.add(const Duration(days: 1095)),
        ),
      ],
      if (_action != AssetAction.retire)
        labelled(
          _action == AssetAction.giveBack
              ? 'Condition when returned'
              : 'Condition',
          AssetCondition.values,
          _condition,
          (value) => setState(() => _condition = value!),
        ),
      if (_action == AssetAction.giveBack && _condition == 'damaged')
        const Text('It will be marked damaged, not available to assign.'),
      if (_action == AssetAction.condition)
        labelled(
          'Mark as (optional)',
          const ['available', 'damaged', 'lost'],
          _status,
          (value) => setState(() => _status = value),
        ),
      if (_action == AssetAction.retire)
        labelled(
          'Outcome',
          const ['retired', 'disposed'],
          _kind,
          (value) => setState(() => _kind = value!),
        ),
      if (_action == AssetAction.giveBack ||
          _action == AssetAction.condition ||
          _action == AssetAction.retire)
        IcueTextField(
          controller: _text,
          validator: _action == AssetAction.retire ? requiredText : null,
          label: _action == AssetAction.retire
              ? 'Reason *'
              : 'Notes (optional)',
          minLines: 2,
          maxLines: 4,
        ),
    ];
    return IcueDialog(
      title: _action.title,
      icon: _icon,
      description: holder == null
          ? asset.name
          : '${asset.name} · now with ${holderName(holder, staffNames.value)}',
      content: Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var index = 0; index < fields.length; index++) ...[
              if (index > 0) const SizedBox(height: 16),
              fields[index],
            ],
          ],
        ),
      ),
      secondaryAction: IcueDialogAction(
        label: 'Cancel',
        variant: IcueButtonVariant.ghost,
        onPressed: _busy
            ? null
            : () => Navigator.of(context, rootNavigator: true).pop(),
      ),
      primaryAction: IcueDialogAction(
        label: switch (_action) {
          AssetAction.assign => 'Assign',
          AssetAction.transfer => 'Transfer',
          AssetAction.giveBack => 'Return',
          AssetAction.condition => 'Save',
          _ => _action.title,
        },
        isLoading: _busy,
        onPressed: _busy ? null : _save,
      ),
    );
  }
}
