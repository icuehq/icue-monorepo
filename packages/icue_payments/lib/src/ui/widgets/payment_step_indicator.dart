import 'package:material_ui/material_ui.dart';

/// Compact horizontal progress indicator for checkout steps.
class PaymentStepIndicator extends StatelessWidget {
  const PaymentStepIndicator({
    required this.currentStep,
    required this.labels,
    super.key,
  });

  /// 1-based index of the currently active step.
  final int currentStep;
  final List<String> labels;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isCompact = MediaQuery.sizeOf(context).width < 360;

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: isCompact ? 12 : 16,
        vertical: isCompact ? 8 : 10,
      ),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: theme.colorScheme.outlineVariant.withValues(alpha: 0.4),
        ),
      ),
      child: Row(
        children: [
          for (var i = 0; i < labels.length; i++) ...[
            if (i > 0)
              Expanded(
                child: Container(
                  height: 2,
                  margin: EdgeInsets.symmetric(horizontal: isCompact ? 6 : 10),
                  color: currentStep >= i + 1
                      ? theme.colorScheme.primary
                      : theme.colorScheme.outlineVariant.withValues(alpha: 0.5),
                ),
              ),
            Expanded(
              child: _StepPill(
                stepNumber: i + 1,
                label: labels[i],
                isCompleted:
                    currentStep > i + 1 ||
                    currentStep == labels.length && i + 1 == labels.length,
                isActive: currentStep == i + 1,
                isCompact: isCompact,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _StepPill extends StatelessWidget {
  const _StepPill({
    required this.stepNumber,
    required this.label,
    required this.isCompleted,
    required this.isActive,
    required this.isCompact,
  });

  final int stepNumber;
  final String label;
  final bool isCompleted;
  final bool isActive;
  final bool isCompact;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;
    final color = isCompleted || isActive ? primary : theme.colorScheme.outline;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: isCompact ? 20 : 24,
          height: isCompact ? 20 : 24,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: isActive
                ? primary
                : isCompleted
                ? primary.withValues(alpha: 0.15)
                : theme.colorScheme.surfaceContainerHighest,
            border: Border.all(color: color, width: isActive ? 2 : 1),
          ),
          child: Center(
            child: isCompleted && !isActive
                ? Icon(
                    Icons.check_rounded,
                    size: isCompact ? 12 : 14,
                    color: primary,
                  )
                : Text(
                    '$stepNumber',
                    style: TextStyle(
                      fontSize: isCompact ? 10 : 11,
                      fontWeight: FontWeight.bold,
                      color: isActive ? theme.colorScheme.onPrimary : color,
                    ),
                  ),
          ),
        ),
        SizedBox(width: isCompact ? 6 : 8),
        Flexible(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              label,
              maxLines: 1,
              style: TextStyle(
                fontSize: isCompact ? 12 : 13,
                fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
                color: isActive
                    ? theme.colorScheme.onSurface
                    : theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
