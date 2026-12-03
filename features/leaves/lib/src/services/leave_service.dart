import 'package:api_client/api_client.dart';
import 'package:injectable/injectable.dart';
import 'package:leaves/src/models/leave_application.dart';
import 'package:leaves/src/models/leave_balance.dart';
import 'package:leaves/src/models/leave_request.dart';

@lazySingleton
class LeaveService {
  const LeaveService(@Named('hrms') this._apiClient);

  final ApiClient _apiClient;

  Future<List<LeaveBalance>> getBalances(int employeeId, int year) async {
    final response = await _apiClient.get<dynamic>(
      '/api/v1/leaves/by-empid/$employeeId/$year',
    );
    return _apiClient.parse(response, leaveBalanceListFromJson);
  }

  /// [status] is `Requested`, `Approved` or `Rejected`.
  Future<List<LeaveApplication>> getApplications(
    int employeeId,
    String status,
  ) async {
    final response = await _apiClient.get<dynamic>(
      '/api/v1/leaves/by-id-status/$employeeId/$status',
    );
    return _apiClient.parse(response, leaveApplicationListFromJson);
  }

  Future<void> submit(LeaveRequestPayload payload) =>
      _apiClient.post<dynamic>('/api/v1/leaves', data: payload.toJson());
}
