import 'package:api_client/api_client.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:leaves/leaves.dart';

void main() {
  test('asks HRMS for the given employee, without Node context', () async {
    final client = ApiClient.hrms(environment: ApiEnvironment.dev);
    final requests = <RequestOptions>[];
    client.dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          requests.add(options);
          handler.resolve(
            Response<dynamic>(requestOptions: options, data: <dynamic>[]),
          );
        },
      ),
    );
    final service = LeaveService(client);

    await service.getBalances(7, 2026);
    await service.getApplications(7, 'Approved');
    await service.submit(
      const LeaveRequestPayload(
        leavetypeFid: 1,
        leavetype: 'Casual',
        leavebalance: 2,
        employeeId: 7,
        fromdate: '2026-12-03',
        todate: '2026-12-03',
        noofdays: 1,
        reason: 'Personal',
        halfday: false,
        createdby: 7,
      ),
    );

    expect(requests.map((r) => r.uri.toString()), [
      'https://hrmscore.itraxpro.com/api/v1/leaves/by-empid/7/2026',
      'https://hrmscore.itraxpro.com/api/v1/leaves/by-id-status/7/Approved',
      'https://hrmscore.itraxpro.com/api/v1/leaves',
    ]);
    expect(
      (requests.last.data as Map<String, dynamic>).containsKey('Source'),
      isFalse,
    );
  });
}
