import 'package:facility_management/facility_management.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('reads image URLs from every response shape', () {
    expect(
      parseImageUrls({
        'Images': [
          {'DocumentId': 1, 'ImageUrl': 'a'},
          {'DocumentId': 2},
        ],
      }),
      {'1': 'a'},
    );
    expect(
      parseImageUrls({
        'data': {'3': 'b'},
      }),
      {'3': 'b'},
    );
    expect(parseImageUrls('oops'), isEmpty);
  });

  test('reads a scanned location and its tasks', () {
    final data = QrCleaningTaskData.fromJson({
      'facility': {'Name': 'Block A', 'QrCode': 'Q1'},
      'tasks': [
        {'Id': '7', 'Status': 'IN_PROGRESS'},
      ],
    });
    expect(data.facility!.qrCode, 'Q1');
    expect(data.tasks.single.id, 7);
    expect(data.tasks.single.taskStatus, FacilityTaskStatus.inProgress);
  });
}
