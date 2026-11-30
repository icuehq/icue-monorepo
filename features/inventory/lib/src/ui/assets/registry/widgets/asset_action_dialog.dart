import 'package:flutter/services.dart';
import 'package:icue_firebase/icue_firebase.dart';
import 'package:icue_ui/icue_ui.dart';
import 'package:inventory/inventory.dart';
import 'package:inventory/src/ui/assets/shared/asset_ui.dart';
import 'package:material_ui/material_ui.dart';

enum AssetAction {
  assign('Assign', 'inventory-asset-assign'),
  transfer('Transfer', 'inventory-asset-transfer'),
  giveBack('Return', 'inventory-asset-return'),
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
  final _erpId = TextEditingController();
  final _expected = TextEditingController();
  final _text = TextEditingController();
  var _type = 'staff';
  late var _condition = widget.asset.condition;
  String? _status;
  var _kind = 'retired';
  var _ack = false;
  var _busy = false;

  AssetAction get _action => widget.action;
  bool get _custody =>
      _action == AssetAction.assign || _action == AssetAction.transfer;

  @override
  void dispose() {
    for (final controller in [_erpId, _expected, _text]) {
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
        'assignee': {
          'type': _type,
          'personErpId': int.parse(_erpId.text.trim()),
        },
        'expectedReturn': opt(_expected),
        'acknowledged': _ack,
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
      done: '${_action.title} done',
    );
    if (mounted) setState(() => _busy = false);
  }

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
    final fields = <Widget>[
      if (_custody) ...[
        labelled(
          'Custodian type',
          const ['staff', 'student', 'department'],
          _type,
          (value) => setState(() => _type = value!),
        ),
        IcueTextField(
          controller: _erpId,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          validator: (value) => int.tryParse((value ?? '').trim()) == null
              ? 'Enter the custodian ERP ID'
              : null,
          label: 'ERP ID *',
        ),
        optionalDate(
          context,
          _expected,
          'Expected return',
          first: now,
          last: now.add(const Duration(days: 1095)),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Custodian acknowledged receipt'),
          value: _ack,
          onChanged: (value) => setState(() => _ack = value),
        ),
      ],
      if (_action != AssetAction.retire)
        labelled(
          _custody
              ? 'Condition at handover'
              : _action == AssetAction.giveBack
              ? 'Condition at return'
              : 'Condition',
          AssetCondition.values,
          _condition,
          (value) => setState(() => _condition = value!),
        ),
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
          label: _action == AssetAction.retire ? 'Reason *' : 'Remarks',
          minLines: 2,
          maxLines: 4,
        ),
    ];
    return IcueDialog(
      title: _action.title,
      icon: _icon,
      description: asset.name,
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
        label: _action == AssetAction.condition ? 'Save' : _action.title,
        isLoading: _busy,
        onPressed: _busy ? null : _save,
      ),
    );
  }
}
