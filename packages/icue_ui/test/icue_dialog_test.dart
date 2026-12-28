import 'package:flutter_test/flutter_test.dart';
import 'package:icue_ui/icue_ui.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('a null title drops the header and its close button', (
    tester,
  ) async {
    Widget dialog(String? title) => MaterialApp(
      home: IcueDialog(
        title: title,
        primaryAction: IcueDialogAction(label: 'Share', onPressed: () {}),
      ),
    );

    await tester.pumpWidget(dialog('Visitor Pass'));
    expect(find.byTooltip('Close'), findsOneWidget);

    await tester.pumpWidget(dialog(null));
    expect(find.byTooltip('Close'), findsNothing);
    expect(find.text('Share'), findsOneWidget);
  });
}
