import 'package:api_client/api_client.dart';

/// The v2.0 payment endpoints answer 200 with the data, or refuse with
/// another 2xx (or `err: true`) and a `message`.
extension PaymentEnvelope on ApiClient {
  /// The body of a successful answer; null after showing the server's message
  /// (unless [quietRefusal]) for a refusal.
  Future<Map<String, dynamic>?> postChecked(
    String path,
    Map<String, dynamic> data, {
    bool quietRefusal = false,
  }) async {
    final response = await post<dynamic>(path, data: data);
    return parse(response, (body) {
      if (response.statusCode == 200 &&
          body is Map<String, dynamic> &&
          body['err'] != true) {
        return body;
      }
      if (!quietRefusal) {
        final message = body is Map<String, dynamic>
            ? body['message'] as String?
            : null;
        onShowErrorMessage?.call(
          message ?? 'Something went wrong. Please try again later.',
        );
      }
      return null;
    });
  }
}

/// The raw order status in an order-status answer, for
/// `PaymentCheckout.orderStatus`.
String? paymentStatusOf(Map<String, dynamic>? body) =>
    body?['Status']?.toString();
