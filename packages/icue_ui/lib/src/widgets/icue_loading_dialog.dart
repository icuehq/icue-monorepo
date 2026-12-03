import 'package:material_ui/material_ui.dart';

/// A blocking progress dialog for a request the user must wait for. Every
/// [show] needs a matching [hide].
abstract final class IcueLoadingDialog {
  static void show(BuildContext context, String message) {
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
    );
  }

  static void hide(BuildContext context) =>
      Navigator.of(context, rootNavigator: true).pop();
}
