import 'package:flutter_test/flutter_test.dart';
import 'package:icue_ui/icue_ui.dart';

void main() {
  test('isNewerVersion compares dotted versions numerically', () {
    expect(IcueAppUpdateService.isNewerVersion('1.0.10', '1.0.9'), isTrue);
    expect(IcueAppUpdateService.isNewerVersion('1.1', '1.0.5'), isTrue);
    expect(IcueAppUpdateService.isNewerVersion('1.0', '1.0.0'), isFalse);
    expect(IcueAppUpdateService.isNewerVersion('1.0.0', '1.0.1'), isFalse);
  });
}
