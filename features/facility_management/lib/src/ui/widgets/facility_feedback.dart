import 'dart:async';

import 'package:facility_management/src/providers/facility_provider.dart';
import 'package:icue_ui/icue_ui.dart';
import 'package:material_ui/material_ui.dart';

/// Awaits a task action and tells the user how it went.
Future<bool> reportTaskResult(
  BuildContext context,
  FacilityProvider provider,
  Future<bool> action,
) async {
  final succeeded = await action;
  if (!context.mounted) return succeeded;
  if (succeeded) {
    IcueToast.success(context, provider.successMessage ?? 'Done');
  } else {
    IcueToast.error(context, provider.errorMessage ?? 'Something went wrong.');
  }
  return succeeded;
}

/// Blocks the screen with a spinner until [hideBusyDialog].
void showBusyDialog(BuildContext context, String message) {
  unawaited(
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => PopScope(
        canPop: false,
        child: AlertDialog(
          content: Row(
            children: [
              const CircularProgressIndicator(),
              const SizedBox(width: 20),
              Expanded(child: Text(message)),
            ],
          ),
        ),
      ),
    ),
  );
}

void hideBusyDialog(BuildContext context) =>
    Navigator.of(context, rootNavigator: true).pop();
