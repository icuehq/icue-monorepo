import 'package:facility_management/src/ui/facility_routes.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Home of a cleaner in basic facility management: one button to scan a QR code.
class FacilityCleanerHome extends StatelessWidget {
  const FacilityCleanerHome({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
        child: Column(
          children: [
            CircleAvatar(
              radius: 70,
              backgroundColor: theme.colorScheme.primary.withValues(alpha: 0.1),
              child: Icon(
                Icons.qr_code_scanner_rounded,
                size: 60,
                color: theme.colorScheme.primary,
              ),
            ),
            const SizedBox(height: 28),
            Text('Facility Cleaning', style: theme.textTheme.headlineSmall),
            const SizedBox(height: 10),
            const Text(
              'Scan the QR code at your cleaning location to begin your task.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 36),
            SizedBox(
              width: double.infinity,
              height: 64,
              child: FilledButton.icon(
                icon: const Icon(Icons.qr_code_scanner, size: 28),
                label: const Text(
                  'Scan QR Code',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                ),
                onPressed: () {
                  HapticFeedback.mediumImpact();
                  context.push(FacilityRoutes.basicScanner);
                },
              ),
            ),
            const SizedBox(height: 28),
            const Text('1. Scan QR  •  2. Take Photos  •  3. Submit'),
          ],
        ),
      ),
    );
  }
}
