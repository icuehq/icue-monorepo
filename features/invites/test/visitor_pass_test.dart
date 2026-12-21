import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:invites/invites.dart';
import 'package:invites/src/ui/widgets/visitor_pass.dart';

void main() {
  const invitee = Invitee(name: 'Ravi Kumar', mobile: '', passcode: '482913');
  const invite = Invite(
    id: 1,
    visitorType: 'Parent',
    inviteType: 'Annual Day',
    eventDate: '12/28/2026',
    eventTime: '16:30',
    venue: 'Main Auditorium, Block A',
    note: '',
    invitees: [invitee],
    invitedBy: 'Priya Sharma',
    inviterRole: 'Principal',
  );

  test('pass renders, and the message carries the details', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final preview = Platform.environment['PASS_PREVIEW'];
    if (preview != null) {
      final loader = FontLoader('packages/icue_ui/Montserrat');
      for (final weight in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
        final file = File(
          '../../packages/icue_ui/fonts/Montserrat-$weight.ttf',
        );
        loader.addFont(
          Future.value(ByteData.sublistView(file.readAsBytesSync())),
        );
      }
      await loader.load();
      final icons = File(
        '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/'
        'material_fonts/MaterialIcons-Regular.otf',
      );
      await (FontLoader('MaterialIcons')..addFont(
            Future.value(ByteData.sublistView(icons.readAsBytesSync())),
          ))
          .load();
    }
    final bytes = await visitorPassPng(
      invite: invite,
      invitee: invitee,
      school: 'Phoenix Greens International School',
      color: const Color(0xFF570987),
    );
    expect(bytes.sublist(1, 4), 'PNG'.codeUnits);
    if (preview != null) File(preview).writeAsBytesSync(bytes);

    final message = visitorPassMessage(invite, invitee, '');
    expect(message, contains('Passcode: 482913'));
    expect(message, contains('Time: 04:30 PM'));
  });
}
