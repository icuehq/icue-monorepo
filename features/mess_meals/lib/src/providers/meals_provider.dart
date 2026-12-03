import 'package:api_client/api_client.dart';
import 'package:auth/auth.dart';
import 'package:flutter/foundation.dart';
import 'package:injectable/injectable.dart';
import 'package:mess_meals/src/models/meal_order.dart';
import 'package:mess_meals/src/models/meals_config.dart';
import 'package:mess_meals/src/models/payment_outcome.dart';
import 'package:mess_meals/src/models/voucher_date_rules.dart';
import 'package:mess_meals/src/models/voucher_purchase.dart';
import 'package:mess_meals/src/services/mess_meals_service.dart';
import 'package:mess_meals/src/services/pending_order_store.dart';

/// State of the voucher purchase flow of the selected student.
@lazySingleton
class MealsProvider extends ChangeNotifier {
  MealsProvider(this._service, this._auth, this._pendingOrders) {
    _studentIdSeen = _auth.selectedStudent?.id;
    _auth.addListener(_onAuthChanged);
  }

  final MessMealsService _service;
  final ParentAuthProvider _auth;
  final PendingOrderStore _pendingOrders;

  MealsConfig? config;
  StudentMessConfig? studentConfig;
  DateTime? effectiveDate;
  List<PurchasedVoucher> purchased = <PurchasedVoucher>[];
  MealCharges? charges;
  bool chargesFailed = false;
  int _chargesRequest = 0;
  bool loading = false;

  List<VoucherPurchase> history = <VoucherPurchase>[];
  bool historyHasMore = true;
  bool loadingMore = false;
  int _historyPage = 1;

  List<VoucherDay> voucherDays = <VoucherDay>[];

  int? _studentIdSeen;

  ParentStudent? get student => _auth.selectedStudent;

  /// Vouchers the student can still buy.
  List<MealVoucher> get buyableVouchers {
    final all = config?.messConfig.vouchers ?? <MealVoucher>[];
    return studentConfig?.buyable(all) ?? all;
  }

  void _onAuthChanged() {
    final id = _auth.selectedStudent?.id;
    if (id == _studentIdSeen) return;
    _studentIdSeen = id;
    reset();
  }

  void reset() {
    config = null;
    studentConfig = null;
    effectiveDate = null;
    purchased = <PurchasedVoucher>[];
    charges = null;
    chargesFailed = false;
    _chargesRequest++;
    loading = false;
    history = <VoucherPurchase>[];
    historyHasMore = true;
    voucherDays = <VoucherDay>[];
    notifyListeners();
  }

  Future<T?> _guard<T>(Future<T?> Function(ParentStudent s) call) async {
    final s = student;
    if (s == null) return null;
    try {
      return await call(s);
    } on ApiException {
      return null; // ApiClient showed the message.
    }
  }

  /// Loads everything the purchase pages need.
  Future<void> loadPurchaseData() async {
    reset();
    loading = true;
    notifyListeners();
    // First, so a payment left unfinished earlier shows in the purchased days.
    await unsettledOrder();
    final results = await Future.wait([
      _guard(_service.getMealsConfig),
      _guard(_service.getEffectiveDate),
      _guard(_service.getPurchasedDates),
      _guard(_service.getStudentMessConfig),
    ]);
    config = results[0] as MealsConfig?;
    effectiveDate = results[1] as DateTime?;
    purchased = (results[2] as List<PurchasedVoucher>?) ?? <PurchasedVoucher>[];
    studentConfig = results[3] as StudentMessConfig?;
    loading = false;
    notifyListeners();
  }

  /// Date rules for [voucher]; null before the config is loaded.
  VoucherDateRules? rulesFor(MealVoucher voucher) {
    final c = config;
    if (c == null) return null;
    return VoucherDateRules(
      config: c.messConfig,
      holidays: c.holidays,
      purchased: purchased,
      voucherTypes: voucher.types,
      now: DateTime.now(),
      effectiveDate: effectiveDate,
    );
  }

  /// The price breakdown, only if it is for [amount].
  MealCharges? chargesFor(num amount) =>
      charges?.amount == amount ? charges : null;

  /// Whether the payable total of [amount] is known, so it can be paid.
  bool chargesReady(num amount) {
    final c = config;
    if (c == null || amount <= 0) return false;
    return !c.convenienceFeeEnabled || chargesFor(amount) != null;
  }

  /// Asks the server for the price breakdown of [amount]; the fee is skipped
  /// when the school does not charge one. Only the latest request counts.
  Future<void> calculateCharges(num amount) async {
    final request = ++_chargesRequest;
    chargesFailed = false;
    if (amount <= 0 || config?.convenienceFeeEnabled == false) {
      charges = null;
      loading = false;
      notifyListeners();
      return;
    }
    if (charges?.amount != amount) {
      charges = null;
    }
    loading = true;
    notifyListeners();
    final result = await _guard((s) => _service.calculateCharges(s, amount));
    if (request != _chargesRequest) return;
    charges = result;
    chargesFailed = chargesFor(amount) == null;
    loading = false;
    notifyListeners();
  }

  /// The order for [selection] with validity ends worked out from the school's calendar.
  MealOrder? buildOrder(MealSelection selection) {
    final c = config;
    if (c == null) return null;
    return MealOrder.build(
      selection: selection,
      config: c.messConfig,
      holidays: {
        for (final h in c.holidays)
          _only(VoucherDateRules.parseServerDate(h.date)),
      },
      purchased: {
        for (final p in purchased)
          _only(VoucherDateRules.parseServerDate(p.date)),
      },
    );
  }

  static DateTime _only(DateTime d) => DateTime(d.year, d.month, d.day);

  /// Creates the order and remembers it until settled; null when the server
  /// refused or the payable total is not known yet.
  Future<PaymentSession?> checkOut(
    MealSelection selection,
    num amount, {
    PaymentMethodCharge? selectedCharge,
    Map<String, dynamic>? paymentMethodsFilters,
    String? paymentMethod,
  }) async {
    final order = buildOrder(selection);
    final c = config;
    if (order == null || c == null || !chargesReady(amount)) return null;
    loading = true;
    notifyListeners();
    final session = await _guard((s) async {
      final session = await _service.checkOut(
        student: s,
        order: order,
        amount: amount,
        convenienceFeeEnabled: c.convenienceFeeEnabled,
        charges: chargesFor(amount),
        selectedCharge: selectedCharge,
        paymentMethodsFilters: paymentMethodsFilters,
        paymentMethod: paymentMethod,
      );
      if (session != null) await _pendingOrders.save(s.id, session.orderId);
      return session;
    });
    loading = false;
    notifyListeners();
    return session;
  }

  /// Asks the server where [orderId] stands, asking again after each of
  /// [retryAfter] while it is unsettled. A settled order is forgotten.
  Future<PaymentOutcome> verifyOrder(
    String orderId,
    ParentStudent student, {
    List<Duration> retryAfter = const <Duration>[],
  }) async {
    var outcome = await _orderOutcome(orderId, student);
    for (final delay in retryAfter) {
      if (_isSettled(outcome)) break;
      await Future<void>.delayed(delay);
      outcome = await _orderOutcome(orderId, student);
    }
    if (_isSettled(outcome) &&
        await _pendingOrders.read(student.id) == orderId) {
      await _pendingOrders.clear(student.id);
    }
    return outcome;
  }

  /// The selected student's remembered order, freshly verified; null if none.
  Future<({String orderId, PaymentOutcome outcome})?> unsettledOrder() async {
    final s = student;
    if (s == null) return null;
    final orderId = await _pendingOrders.read(s.id);
    if (orderId == null) return null;
    return (orderId: orderId, outcome: await verifyOrder(orderId, s));
  }

  /// Drops the remembered order of [student]: its gateway never opened.
  Future<void> forgetOrder(ParentStudent student) =>
      _pendingOrders.clear(student.id);

  static bool _isSettled(PaymentOutcome outcome) =>
      outcome == PaymentOutcome.paid || outcome == PaymentOutcome.failed;

  Future<PaymentOutcome> _orderOutcome(
    String orderId,
    ParentStudent student,
  ) async {
    try {
      return PaymentOutcome.fromStatus(
        await _service.refreshOrderStatus(student, orderId),
      );
    } on ApiException {
      return PaymentOutcome.pending; // ApiClient showed the message.
    }
  }

  Future<void> loadHistory() async {
    history = <VoucherPurchase>[];
    historyHasMore = true;
    _historyPage = 1;
    loading = true;
    notifyListeners();
    await _fetchHistoryPage();
    loading = false;
    notifyListeners();
  }

  Future<void> loadMoreHistory() async {
    if (loading || loadingMore || !historyHasMore) return;
    loadingMore = true;
    _historyPage++;
    notifyListeners();
    await _fetchHistoryPage();
    loadingMore = false;
    notifyListeners();
  }

  Future<void> _fetchHistoryPage() async {
    final page = await _guard(
      (s) => _service.getPurchases(s, page: _historyPage),
    );
    if (page == null) {
      historyHasMore = false;
      return;
    }
    history = [...history, ...page.items];
    historyHasMore = page.hasMore;
  }

  Future<void> loadVoucherDays(int voucherId) async {
    voucherDays = <VoucherDay>[];
    loading = true;
    notifyListeners();
    voucherDays =
        await _guard((s) => _service.getVoucherDays(s, voucherId)) ??
        <VoucherDay>[];
    loading = false;
    notifyListeners();
  }

  @override
  void dispose() {
    _auth.removeListener(_onAuthChanged);
    super.dispose();
  }
}
