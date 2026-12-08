import 'package:icue_ui/icue_ui.dart';
import 'package:material_ui/material_ui.dart';

class ReportEmptyState extends StatelessWidget {
  const ReportEmptyState({
    super.key,
    this.message = 'No records found for the selected criteria.',
    this.icon = Icons.assessment_outlined,
    this.onRetry,
  });

  final String message;
  final IconData icon;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 48),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircleAvatar(
              radius: 36,
              backgroundColor: Colors.grey.shade100,
              child: Icon(icon, size: 36, color: Colors.grey.shade400),
            ),
            const SizedBox(height: 16),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                color: Colors.grey.shade600,
                fontWeight: FontWeight.w500,
              ),
            ),
            if (onRetry != null) ...[
              const SizedBox(height: 16),
              IcueButton(
                label: 'Refresh',
                onPressed: onRetry,
                variant: IcueButtonVariant.outline,
                leadingIcon: Icons.refresh,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
