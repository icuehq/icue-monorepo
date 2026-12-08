import 'package:auth/auth.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('class subjects survive a JSON round trip', () {
    final parsed = UserClass.fromJson(<String, dynamic>{
      'Standard': 'V',
      'ClassId': 5,
      'Sections': <dynamic>['A'],
      'SubjectInfo': <dynamic>[
        <String, dynamic>{
          'Section': 'A',
          'Subjects': <dynamic>[
            <String, dynamic>{'SubjectId': 3, 'Subject': 'Maths'},
          ],
        },
      ],
    });

    final copy = UserClass.fromJson(parsed.toJson());

    expect(copy.subjectInfo.single.subjects.single.subject, 'Maths');
  });
}
