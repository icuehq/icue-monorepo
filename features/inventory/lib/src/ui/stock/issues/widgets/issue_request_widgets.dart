import 'package:icue_ui/icue_ui.dart';
import 'package:inventory/inventory.dart';
import 'package:inventory/src/ui/shared/widgets/inventory_status_chip.dart';
import 'package:material_ui/material_ui.dart';

/// Section container shared by the request screen's blocks.
class IssueSection extends StatelessWidget {
  const IssueSection({
    required this.title,
    required this.child,
    this.trailing,
    super.key,
  });

  final String title;
  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: theme.colorScheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                ?trailing,
              ],
            ),
            const SizedBox(height: 10),
            child,
          ],
        ),
      ),
    );
  }
}

/// Request → Approval → Issued progress, so the next step is obvious.
class IssueProgress extends StatelessWidget {
  const IssueProgress(this.request, {super.key});

  final InventoryIssueRequest request;

  @override
  Widget build(BuildContext context) {
    final rejected = request.status == 'rejected';
    final decided = !request.isPending;
    final issuing = request.status == 'partially_issued';
    final issued = request.status == 'issued';
    final steps = [
      ('Requested', true, false),
      (rejected ? 'Rejected' : 'Approved', decided, rejected),
      (issuing ? 'Partly issued' : 'Issued', issued || issuing, false),
    ];
    final theme = Theme.of(context);
    return Row(
      children: [
        for (final (index, (label, done, failed)) in steps.indexed) ...[
          if (index > 0)
            Expanded(
              child: Divider(
                color: done
                    ? theme.colorScheme.primary
                    : theme.colorScheme.outlineVariant,
                thickness: 2,
              ),
            ),
          Column(
            children: [
              Icon(
                failed
                    ? Icons.cancel_rounded
                    : done
                    ? Icons.check_circle_rounded
                    : Icons.radio_button_unchecked_rounded,
                size: 22,
                color: failed
                    ? theme.colorScheme.error
                    : done
                    ? theme.colorScheme.primary
                    : theme.colorScheme.outline,
              ),
              const SizedBox(height: 2),
              Text(label, style: theme.textTheme.labelSmall),
            ],
          ),
        ],
      ],
    );
  }
}

/// What the request is for, where it stands and what happens next.
class IssueSummary extends StatelessWidget {
  const IssueSummary({
    required this.request,
    required this.nextStep,
    super.key,
  });

  final InventoryIssueRequest request;
  final String nextStep;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return IssueSection(
      title: request.number,
      trailing: InventoryStatusChip(request.status),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            request.purpose,
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 16),
          IssueProgress(request),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: theme.colorScheme.primary.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.info_outline_rounded,
                  size: 18,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(nextStep, style: theme.textTheme.bodyMedium),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Who asked, when, and from where.
class IssueDetails extends StatelessWidget {
  const IssueDetails({
    required this.request,
    required this.requester,
    required this.storeName,
    required this.categoryName,
    required this.approval,
    super.key,
  });

  final InventoryIssueRequest request;
  final String requester;
  final String storeName;
  final String? categoryName;

  /// Label and value rows about the approver.
  final List<(String, String)> approval;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final destination = request.destination ?? '';
    final note = request.approvalComment ?? '';
    final rows = [
      ('Requested by', requester),
      if (request.createdAt case final at?)
        ('Requested on', at.toIndianTime().toNumericDate()),
      ('Store', storeName),
      if (categoryName case final name?) ('Category', name),
      if (destination.isNotEmpty) ('Destination', destination),
      ...approval,
      if (note.isNotEmpty)
        (request.status == 'rejected' ? 'Reason' : 'Approver note', note),
    ];
    return IssueSection(
      title: 'Details',
      child: Column(
        children: [
          for (final (label, value) in rows)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 120,
                    child: Text(
                      label,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      value,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// Each item with requested / approved / issued, and the one field the current
/// step needs: the quantity to approve, or the quantity to issue now.
class IssueItems extends StatelessWidget {
  const IssueItems({
    required this.request,
    required this.itemName,
    required this.unitOf,
    this.approvedControllers,
    this.issueControllers,
    this.isAsset,
    this.onAssign,
    super.key,
  });

  final InventoryIssueRequest request;
  final String Function(String itemId) itemName;
  final String Function(String itemId) unitOf;

  /// One controller per line while the approver is deciding, else null.
  final List<TextEditingController>? approvedControllers;

  /// One controller per line while stock can be issued, else null.
  final List<TextEditingController>? issueControllers;

  /// Asset lines are given out one unit at a time with [onAssign] instead of a quantity.
  final bool Function(String itemId)? isAsset;
  final void Function(RequestLine line)? onAssign;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    Widget figure(String label, double? value) => Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          Text(
            value?.toQuantityText() ?? '—',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
    Widget field(
      TextEditingController controller,
      String label,
      String unit, [
      String? helper,
    ]) => Padding(
      padding: const EdgeInsets.only(top: 10),
      child: IcueTextField(
        controller: controller,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        inputFormatters: [decimalInputFormatter],
        label: label,
        suffixText: unit.isEmpty ? null : unit,
        helperText: helper,
      ),
    );

    return IssueSection(
      title: 'Items (${request.lineItems.length})',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (index, line) in request.lineItems.indexed) ...[
            if (index > 0) const Divider(height: 28),
            Text(
              [
                itemName(line.itemId),
                if (unitOf(line.itemId).isNotEmpty) unitOf(line.itemId),
              ].join(' · '),
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                figure('Requested', line.requested),
                figure('Approved', line.approved),
                figure('Issued', line.issued),
              ],
            ),
            if (approvedControllers case final controllers?)
              field(
                controllers[index],
                'Quantity to approve',
                unitOf(line.itemId),
              ),
            if (issueControllers case final controllers?
                when line.remaining > 0)
              if (isAsset?.call(line.itemId) ?? false)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: IcueButton(
                    label:
                        'Assign a unit (${line.remaining.toQuantityText()} left)',
                    leadingIcon: Icons.person_add_alt_1_outlined,
                    variant: IcueButtonVariant.outline,
                    onPressed: onAssign == null ? null : () => onAssign!(line),
                  ),
                )
              else
                field(
                  controllers[index],
                  'Quantity to issue now',
                  unitOf(line.itemId),
                  '${line.remaining.toQuantityText()} left to issue',
                ),
          ],
        ],
      ),
    );
  }
}
