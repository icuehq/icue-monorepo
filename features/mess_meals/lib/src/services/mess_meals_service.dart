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

/// Page of wallet recharges with whether the server has more.
class WalletRechargePage {
  const WalletRechargePage({required this.items, required this.hasMore});

  final List<WalletRecharge> items;
  final bool hasMore;
}

/// Endpoints of Mess & Meals (all `/v2.0`). Besides 4xx/5xx (shown by
/// `ApiClient`), the server answers some refusals with a 2xx other than 200
/// and a `message`; those are shown the same way and yield null.
@lazySingleton
class MessMealsService {
  MessMealsService(this._apiClient);

  final ApiClient _apiClient;

  /// Sibling ids per student id, refreshed by every [getSiblings]. Balances
  /// are not cached: they must be current.
  final _siblingIds = <int, List<int>>{};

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
  }) => _apiClient.postChecked(path, data, quietRefusal: quietRefusal);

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

  Future<PaymentCharges?> fetchVoucherCharges(
    ParentStudent s,
    num amount,
  ) async {
    final body = await _post('/v2.0/calcMealVoucherCharges', <String, dynamic>{
      ..._scope(s),
      'Amount': amount,
    });
    return body == null ? null : PaymentCharges.fromJson(body);
  }

  /// Creates the order and the gateway session. [charge] is null when the
  /// school charges no convenience fee.
  Future<PaymentSession?> createVoucherOrder({
    required ParentStudent student,
    required MealOrder order,
    required num amount,
    required bool convenienceFeeEnabled,
    required PaymentMethodCharge? charge,
    required String paymentMethod,
    Map<String, dynamic>? paymentMethodsFilters,
  }) async {
    final body = await _post('/v2.0/messPaymentCheckOut', <String, dynamic>{
      ..._scope(student),
      'FeeType': 'Mess Voucher',
      'AdmissionNumber': student.admissionNumber,
      'EnabledConvenienceFee': convenienceFeeEnabled,
      'PymntMethod': paymentMethod,
      if (charge != null)
        ...charge.toCheckoutJson()
      else ...<String, dynamic>{
        'Amount': amount,
        'IsShowConvCharges': false,
        'VndrAmount': 0,
        'ConvenienceFee': 0,
      },
      'OrderAmount': charge?.total ?? amount,
      'PaymentMode': 'Online',
      'DaysEligible': order.daysEligible.map((e) => e.toJson()).toList(),
      'DatesAppl': order.datesApplied,
      'SubDomain': 'phoenix-purchases.itraxpro.com',
      'StandardType': 'STUDENT',
      'PaymentMethodsFilters': ?paymentMethodsFilters,
    });
    return PaymentSession.tryParse(body);
  }

  /// Tells the server to refresh the order's payment status after the gateway
  /// reported success, returning the server `Status` string if available.
  Future<String?> voucherOrderStatus(ParentStudent s, String orderId) async {
    final body = await _post('/v2.0/messOrderStatus', <String, dynamic>{
      'StudentId': s.id,
      'order_id': orderId,
    });
    return paymentStatusOf(body);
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

  /// Recharges of all the siblings, not only [s].
  Future<WalletRechargePage?> getWalletRecharges(
    ParentStudent s,
    RechargeFilter filter, {
    required int page,
    int pageSize = 20,
  }) async {
    if (!_siblingIds.containsKey(s.id)) await getSiblings(s);
    final siblingIds = _siblingIds[s.id];
    if (siblingIds == null) return null;
    final body = await _post('/v2.0/fetchUserWalletPayments', <String, dynamic>{
      'PersonIds': siblingIds,
      ...filter.toJson(),
      'PageNumber': page,
      'PageSize': pageSize,
      ..._scope(s),
    });
    if (body == null) return null;
    final metadata = body['metadata'] as List<dynamic>? ?? <dynamic>[];
    final total = metadata.isEmpty
        ? 0
        : (metadata.first as Map<String, dynamic>)['total'] as num? ?? 0;
    return WalletRechargePage(
      items: (body['data'] as List<dynamic>? ?? <dynamic>[])
          .map((e) => WalletRecharge.fromJson(e as Map<String, dynamic>))
          .toList(),
      hasMore: page * pageSize < total,
    );
  }

  Future<List<WalletSibling>?> getSiblings(
    ParentStudent s, {
    bool quietRefusal = false,
  }) async {
    final body = await _post(
      '/v2.0/getSiblings',
      _scope(s),
      quietRefusal: quietRefusal,
    );
    final siblings = (body?['data'] as List<dynamic>?)
        ?.map((e) => WalletSibling.fromJson(e as Map<String, dynamic>))
        .toList();
    if (siblings != null) {
      _siblingIds[s.id] = [for (final sibling in siblings) sibling.id];
    }
    return siblings;
  }

  Future<PaymentCharges?> fetchTopUpCharges(ParentStudent s, num amount) async {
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

  Future<PaymentSession?> createTopUpOrder({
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
    return PaymentSession.tryParse(body);
  }

  Future<String?> topUpOrderStatus(ParentStudent s, String orderId) async {
    final body = await _post('/v2.0/walletTopUpStatus', <String, dynamic>{
      ..._scope(s),
      'order_id': orderId,
    });
    return paymentStatusOf(body);
  }
}
