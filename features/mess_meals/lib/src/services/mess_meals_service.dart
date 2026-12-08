import 'package:api_client/api_client.dart';
import 'package:auth/auth.dart';
import 'package:icue_payments/icue_payments.dart';
import 'package:injectable/injectable.dart';
import 'package:intl/intl.dart';
import 'package:mess_meals/src/models/meal_order.dart';
import 'package:mess_meals/src/models/meals_config.dart';
import 'package:mess_meals/src/models/voucher_purchase.dart';
import 'package:mess_meals/src/models/wallet.dart';

/// Page of past purchases with whether the server may have more.
class VoucherPurchasePage {
  const VoucherPurchasePage({required this.items, required this.hasMore});

  final List<VoucherPurchase> items;
  final bool hasMore;
}

/// Endpoints of Mess & Meals (all `/v2.0`). Besides 4xx/5xx (shown by
/// `ApiClient`), the server answers some refusals with a 2xx other than 200
/// and a `message`; those are shown the same way and yield null.
@lazySingleton
class MessMealsService {
  const MessMealsService(this._apiClient);

  final ApiClient _apiClient;

  /// Body fields every mess endpoint wants for the student.
  static Map<String, dynamic> _scope(ParentStudent s) => <String, dynamic>{
    'OrganizationId': s.organizationId,
    'ZoneId': s.zoneId,
    'BranchId': s.branchId,
    'StudentId': s.id,
  };

  Future<Map<String, dynamic>?> _post(
    String path,
    Map<String, dynamic> data, {
    bool quietRefusal = false,
  }) async {
    final response = await _apiClient.post<dynamic>(path, data: data);
    return _apiClient.parse(response, (body) {
      if (response.statusCode == 200 &&
          body is Map<String, dynamic> &&
          body['err'] != true) {
        return body;
      }
      if (!quietRefusal) {
        final message = body is Map<String, dynamic>
            ? body['message'] as String?
            : null;
        _apiClient.onShowErrorMessage?.call(
          message ?? 'Something went wrong. Please try again later.',
        );
      }
      return null;
    });
  }

  Future<StudentMessConfig?> getStudentMessConfig(ParentStudent s) async {
    // "Mess config details not found" just means the student has none yet.
    final body = await _post(
      '/v2.0/getStuMessCnfg',
      _scope(s),
      quietRefusal: true,
    );
    return body == null ? null : StudentMessConfig.fromJson(body);
  }

  Future<MealsConfig?> getMealsConfig(ParentStudent s) async {
    final body = await _post('/v2.0/getMealCnfgForApp', _scope(s));
    return body == null ? null : MealsConfig.fromJson(body);
  }

  /// First day a voucher can start from; null when the server sends none.
  Future<DateTime?> getEffectiveDate(ParentStudent s) async {
    final body = await _post('/v2.0/getMealVoucherEffectiveDate', _scope(s));
    final date = body?['EffectiveDate'] as String?;
    return date == null ? null : DateFormat('yyyy-MM-dd').parse(date);
  }

  Future<List<PurchasedVoucher>?> getPurchasedDates(ParentStudent s) async {
    final body = await _post('/v2.0/getStuPurchasedDates', <String, dynamic>{
      ..._scope(s),
      'DelPastDts': true,
    });
    return (body?['Vouchers'] as List<dynamic>?)
        ?.map((e) => PurchasedVoucher.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<PaymentCharges?> calculateCharges(ParentStudent s, num amount) async {
    final body = await _post('/v2.0/calcMealVoucherCharges', <String, dynamic>{
      ..._scope(s),
      'Amount': amount,
    });
    return body == null ? null : PaymentCharges.fromJson(body);
  }

  /// Creates the order and the gateway session. [charges] is null when the
  /// school charges no convenience fee.
  Future<PaymentSession?> checkOut({
    required ParentStudent student,
    required MealOrder order,
    required num amount,
    required bool convenienceFeeEnabled,
    required PaymentCharges? charges,
    PaymentMethodCharge? selectedCharge,
    Map<String, dynamic>? paymentMethodsFilters,
    String? paymentMethod,
  }) async {
    final effectiveCharge = selectedCharge ?? charges?.asMethodCharge();
    final resolvedMethod =
        paymentMethod ??
        (effectiveCharge != null && effectiveCharge.paymentMethod.isNotEmpty
            ? effectiveCharge.paymentMethod
            : 'ALL');
    final body = await _post('/v2.0/messPaymentCheckOut', <String, dynamic>{
      ..._scope(student),
      'FeeType': 'Mess Voucher',
      'AdmissionNumber': student.admissionNumber,
      'EnabledConvenienceFee': convenienceFeeEnabled,
      'PymntMethod': resolvedMethod,
      if (effectiveCharge != null)
        ...effectiveCharge.toCheckoutJson()
      else ...<String, dynamic>{
        'Amount': amount,
        'IsShowConvCharges': false,
        'VndrAmount': 0,
        'ConvenienceFee': 0,
      },
      'OrderAmount': effectiveCharge?.total ?? amount,
      'PaymentMode': 'Online',
      'DaysEligible': order.daysEligible.map((e) => e.toJson()).toList(),
      'DatesAppl': order.datesApplied,
      'SubDomain': 'phoenix-purchases.itraxpro.com',
      'StandardType': 'STUDENT',
      'PaymentMethodsFilters': ?paymentMethodsFilters,
    });
    if (body == null) return null;
    return PaymentSession(
      orderId: '${body['OrderId']}',
      sessionId: '${body['paymentSessionId']}',
    );
  }

  /// Tells the server to refresh the order's payment status after the gateway
  /// reported success, returning the server `Status` string if available.
  Future<String?> refreshOrderStatus(ParentStudent s, String orderId) async {
    final body = await _post('/v2.0/messOrderStatus', <String, dynamic>{
      'StudentId': s.id,
      'order_id': orderId,
    });
    return body?['Status']?.toString();
  }

  Future<VoucherPurchasePage?> getPurchases(
    ParentStudent s, {
    required int page,
    int pageSize = 10,
  }) async {
    final body = await _post('/v2.0/getMealVouchers', <String, dynamic>{
      'PageNumber': page,
      'PageSize': pageSize,
      ..._scope(s),
    });
    if (body == null) return null;
    final items = (body['data'] as List<dynamic>? ?? <dynamic>[])
        .map((e) => VoucherPurchase.fromJson(e as Map<String, dynamic>))
        .toList();
    // The server does not say how many there are: a full page means maybe more.
    return VoucherPurchasePage(items: items, hasMore: items.length >= pageSize);
  }

  Future<List<VoucherDay>?> getVoucherDays(
    ParentStudent s,
    int voucherId,
  ) async {
    final body = await _post('/v2.0/getMealVoucherDetails', <String, dynamic>{
      ..._scope(s),
      'VoucherId': voucherId,
    });
    return (body?['DatesAppl'] as List<dynamic>?)
        ?.map((e) => VoucherDay.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<List<WalletSibling>?> getSiblings(ParentStudent s) async {
    final body = await _post('/v2.0/getSiblings', _scope(s));
    return (body?['data'] as List<dynamic>?)
        ?.map((e) => WalletSibling.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<PaymentCharges?> calculateTopUpCharges(
    ParentStudent s,
    num amount,
  ) async {
    final body = await _post('/v2.0/calcChargesByAmt', <String, dynamic>{
      ..._scope(s),
      'Amount': amount,
      'ConvType': 'WALLET_TOPUP',
    });
    // Only the per-method figures come back, so the amount is filled in.
    return body == null
        ? null
        : PaymentCharges.fromJson(<String, dynamic>{
            'Amount': amount,
            'TotalAmt': amount,
            ...body,
          });
  }

  Future<PaymentSession?> walletTopUp({
    required ParentStudent student,
    required WalletTopUp topUp,
    required PaymentMethodCharge charge,
    required String paymentMethod,
    Map<String, dynamic>? paymentMethodsFilters,
  }) async {
    final body = await _post('/v2.0/walletTopUp', <String, dynamic>{
      ..._scope(student),
      'EnabledConvenienceFee': true,
      'PymntMethod': paymentMethod,
      ...charge.toCheckoutJson(),
      'OrderAmount': charge.total,
      'Students': [
        for (final entry in topUp.amounts.entries)
          <String, dynamic>{...entry.key.toJson(), 'Amount': entry.value},
      ],
      'PaymentMethodsFilters': ?paymentMethodsFilters,
    });
    if (body == null) return null;
    final orderId = body['OrderId'] ?? body['order_id'];
    final sessionId = body['paymentSessionId'];
    // Without the order id the payment could neither start nor be confirmed.
    if (orderId == null || sessionId == null) return null;
    return PaymentSession(orderId: '$orderId', sessionId: '$sessionId');
  }

  Future<String?> refreshTopUpStatus(ParentStudent s, String orderId) async {
    final body = await _post('/v2.0/walletTopUpStatus', <String, dynamic>{
      ..._scope(s),
      'order_id': orderId,
    });
    return body?['Status']?.toString();
  }
}
