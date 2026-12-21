import 'package:flutter_test/flutter_test.dart';
import 'package:icue_ui/icue_ui.dart';

void main() {
  test('IcueQrCode.toPng renders a PNG', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final bytes = await IcueQrCode.toPng('123456');
    expect(bytes.sublist(1, 4), 'PNG'.codeUnits);
  });
}
