import 'package:auth/auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mess_meals/src/models/meals_config.dart';
import 'package:mess_meals/src/models/payment_outcome.dart';
import 'package:mess_meals/src/models/voucher_purchase.dart';
import 'package:mess_meals/src/providers/meals_provider.dart';
import 'package:mess_meals/src/services/mess_meals_service.dart';
import 'package:mess_meals/src/services/pending_order_store.dart';

class _Auth extends Fake implements ParentAuthProvider {
  _Auth(this.selectedStudent);

  @override
  final ParentStudent selectedStudent;

  @override
  void addListener(void Function() listener) {}
}

class _Store extends Fake implements PendingOrderStore {
  final orders = <int, String>{};

  @override
  Future<String?> read(int studentId) async => orders[studentId];

  @override
  Future<void> clear(int studentId) async => orders.remove(studentId);
}

class _Service extends Fake implements MessMealsService {
  final statuses = <String?>[];
  final charges = <num, Future<MealCharges?>>{};
  int statusCalls = 0;

  @override
  Future<String?> refreshOrderStatus(ParentStudent s, String orderId) async =>
      statuses[statusCalls++];

  @override
  Future<MealCharges?> calculateCharges(ParentStudent s, num amount) =>
      charges[amount]!;

  @override
  Future<MealCharges?> calculateTopUpCharges(ParentStudent s, num amount) =>
      charges[amount]!;

  @override
  Future<String?> refreshTopUpStatus(ParentStudent s, String orderId) async =>
      statuses[statusCalls++];
}

const _config = MealsConfig(
  messConfig: MessConfig(
    vouchers: [],
    daysForBuyVoucher: 14,
    voucherEligibleDays: 1,
    todayBuyBeforeTime: '',
    isSaturdayHoliday: false,
    includeHolidays: false,
    buyDayBefore: false,
  ),
  rules: [],
  holidays: [],
  convenienceFeeEnabled: true,
);

MealCharges _charges(num amount) => MealCharges(
  amount: amount,
  convenienceFee: 1,
  showConvenienceFee: true,
  vendorAmount: 0,
  total: amount + 1,
);

void main() {
  final student = ParentStudent.fromJson(const <String, dynamic>{
    'OrganizationId': 1,
    'BranchId': 2,
    'ZoneId': 3,
    'Id': 4,
    'Name': 'Asha',
    'AdmissionNumber': 'A-9',
    'ClassId': 1,
    'Gender': 'F',
    'ParentAppFeature': {'Id': 1, 'Name': 'x'},
  });
  late _Service service;
  late _Store store;
  late MealsProvider provider;

  setUp(() {
    service = _Service();
    store = _Store()..orders[4] = 'o1';
    provider = MealsProvider(service, _Auth(student), store);
  });

  test('unknown statuses count as pending, never as unpaid', () {
    expect(PaymentOutcome.fromStatus('Paid'), PaymentOutcome.paid);
    expect(PaymentOutcome.fromStatus('ACTIVE'), PaymentOutcome.open);
    expect(PaymentOutcome.fromStatus('EXPIRED'), PaymentOutcome.failed);
    expect(PaymentOutcome.fromStatus('FLAGGED'), PaymentOutcome.pending);
    expect(PaymentOutcome.fromStatus(null), PaymentOutcome.pending);
  });

  test('verification asks again until settled, then forgets', () async {
    service.statuses.addAll(['ACTIVE', null, 'PAID', 'unused']);
    final outcome = await provider.verifyOrder(
      'o1',
      student,
      retryAfter: List.filled(3, Duration.zero),
    );
    expect(outcome, PaymentOutcome.paid);
    expect(service.statusCalls, 3);
    expect(store.orders, isEmpty);
  });

  test('an unsettled order stays remembered', () async {
    service.statuses.add('ACTIVE');
    expect((await provider.unsettledOrder())?.outcome, PaymentOutcome.open);
    expect(store.orders[4], 'o1');
  });

  test('verifying an older order keeps the newer one', () async {
    service.statuses.add('EXPIRED');
    await provider.verifyOrder('old', student);
    expect(store.orders[4], 'o1');
  });

  test('payment waits for the fee and ignores late answers', () async {
    provider.config = _config;
    final slow = Future<MealCharges?>.delayed(
      const Duration(milliseconds: 10),
      () => _charges(100),
    );
    service.charges[100] = slow;
    service.charges[200] = Future.value(_charges(200));
    final first = provider.calculateCharges(100);
    expect(provider.chargesReady(100), isFalse);
    await provider.calculateCharges(200);
    await first;
    expect(provider.charges?.amount, 200);
    expect(provider.chargesReady(200), isTrue);
    expect(provider.chargesReady(100), isFalse);
  });

  test('a failed fee lookup blocks payment', () async {
    provider.config = _config;
    service.charges[100] = Future.value();
    await provider.calculateCharges(100);
    expect(provider.chargesFailed, isTrue);
    expect(provider.chargesReady(100), isFalse);
  });

  test('voucher fees are never used for a top-up', () async {
    provider.config = _config;
    service.charges[100] = Future.value(_charges(100));
    await provider.calculateCharges(100);
    expect(provider.chargesReady(100, wallet: true), isFalse);
    await provider.calculateCharges(100, wallet: true);
    expect(provider.chargesReady(100, wallet: true), isTrue);
    expect(provider.chargesFor(100), isNull);
  });

  test('a top-up order is remembered apart from voucher orders', () async {
    store.orders[-4] = 'w1';
    service.statuses.add('PAID');
    final earlier = await provider.unsettledOrder(wallet: true);
    expect(earlier?.orderId, 'w1');
    expect(store.orders, {4: 'o1'});
  });
}
