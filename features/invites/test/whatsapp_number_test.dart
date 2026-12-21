import 'package:flutter_test/flutter_test.dart';
import 'package:invites/src/ui/widgets/share_pass_button.dart';

void main() {
  test('whatsappNumber adds the country code to Indian mobiles only', () {
    expect(whatsappNumber('9876543210'), '919876543210');
    expect(whatsappNumber('+91 98765-43210'), '919876543210');
    expect(whatsappNumber('9123456789'), '919123456789');
    for (final raw in [
      '919876543210',
      '09876543210',
      '0091 98765 43210',
      '+91 09876543210',
      '(+91) 98765 43210',
      ' 98765 43210 ',
    ]) {
      expect(whatsappNumber(raw), '919876543210', reason: raw);
    }
    expect(whatsappNumber('+65 9123 4567'), isNull);
    expect(whatsappNumber('+1 987 654 3210'), isNull);
    expect(whatsappNumber('12345'), isNull);
    expect(whatsappNumber(''), isNull);
  });
}
