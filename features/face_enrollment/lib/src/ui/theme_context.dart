import 'package:material_ui/material_ui.dart';

extension ThemeContext on BuildContext {
  ColorScheme get scheme => Theme.of(this).colorScheme;
}
