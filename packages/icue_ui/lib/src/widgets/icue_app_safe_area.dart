import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Keeps the whole app, including sheets and dialogs, clear of the home
/// indicator, Android navigation bar and landscape notches. Wrap the app with it once, outermost in
/// `MaterialApp.builder`; screens then need no bottom or side inset handling.
class IcueAppSafeArea extends StatelessWidget {
  const IcueAppSafeArea({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.surface;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        systemNavigationBarColor: color,
        systemNavigationBarIconBrightness: Brightness.dark,
      ),
      child: ColoredBox(
        color: color,
        child: SafeArea(top: false, child: child),
      ),
    );
  }
}
