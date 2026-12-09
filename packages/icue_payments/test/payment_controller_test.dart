import 'package:flutter_test/flutter_test.dart';
import 'package:icue_payments/icue_payments.dart';

class _Store extends Fake implements PendingOrderStore {
  final orders = <String, String>{};

  @override
  Future<void> save(String orderKey, String orderId) async =>
      orders[orderKey] = orderId;

  @override
  Future<String?> read(String orderKey) async => orders[orderKey];

  @override
  Future<void> clear(String orderKey) async => orders.remove(orderKey);
}

class _Checkout extends PaymentCheckout {
  @override
  final String orderKey = 'meal-4';

  @override
  num amount = 100;

  @override
  final bool hasFees = true;

  final statuses = <String?>[];
  final chargesByAmount = <num, Future<PaymentCharges?>>{};
  int statusCalls = 0;

  @override
  Future<PaymentCharges?> fetchCharges() => chargesByAmount[amount]!;

  @override
  Future<PaymentSession?> createOrder(
    PaymentOption option,
    PaymentMethodCharge? charge,
  ) async => const PaymentSession(orderId: 'o-new', sessionId: 's-new');

  @override
  Future<String?> orderStatus(String orderId) async => statuses[statusCalls++];
}

PaymentCharges _charges(num amount) => PaymentCharges(
  amount: amount,
  convenienceFee: 1,
  showConvenienceFee: true,
  vendorAmount: 0,
  total: amount + 1,
);

void main() {
  late _Checkout checkout;
  late _Store store;
  late PaymentController controller;

  setUp(() {
    checkout = _Checkout();
    store = _Store()..orders['meal-4'] = 'o1';
    controller = PaymentController(checkout, store);
  });

  test('unknown statuses count as pending, never as unpaid', () {
    expect(PaymentOutcome.fromStatus('Paid'), PaymentOutcome.paid);
    expect(PaymentOutcome.fromStatus('ACTIVE'), PaymentOutcome.open);
    expect(PaymentOutcome.fromStatus('EXPIRED'), PaymentOutcome.failed);
    expect(PaymentOutcome.fromStatus('FLAGGED'), PaymentOutcome.pending);
    expect(PaymentOutcome.fromStatus(null), PaymentOutcome.pending);
  });

  test('verification asks again until settled, then forgets', () async {
    checkout.statuses.addAll(['ACTIVE', null, 'PAID', 'unused']);
    final outcome = await controller.verifyOrder(
      'o1',
      retryAfter: List.filled(3, Duration.zero),
    );
    expect(outcome, PaymentOutcome.paid);
    expect(checkout.statusCalls, 3);
    expect(store.orders, isEmpty);
  });

  test('an unsettled order stays remembered', () async {
    checkout.statuses.add('ACTIVE');
    expect((await controller.unsettledOrder())?.outcome, PaymentOutcome.open);
    expect(store.orders['meal-4'], 'o1');
  });

  test('verifying an older order keeps the newer one', () async {
    checkout.statuses.add('EXPIRED');
    await controller.verifyOrder('old');
    expect(store.orders['meal-4'], 'o1');
  });

  test('payment waits for the fee and ignores late answers', () async {
    checkout.chargesByAmount[100] = Future<PaymentCharges?>.delayed(
      const Duration(milliseconds: 10),
      () => _charges(100),
    );
    checkout.chargesByAmount[200] = Future.value(_charges(200));

    final first = controller.loadCharges();
    expect(controller.chargesReady, isFalse);

    checkout.amount = 200;
    await controller.loadCharges();
    await first;

    expect(controller.currentCharges?.amount, 200);
    expect(controller.chargesReady, isTrue);
  });

  test('a failed fee lookup blocks payment', () async {
    checkout.chargesByAmount[100] = Future.value();
    await controller.loadCharges();
    expect(controller.chargesFailed, isTrue);
    expect(controller.chargesReady, isFalse);
    expect(await controller.createOrder(PaymentOption.upi), isNull);
  });

  test('verification finishes and clears store after dispose', () async {
    checkout.statuses.addAll(['ACTIVE', 'PAID']);
    final pending = controller.verifyOrder(
      'o1',
      retryAfter: const [Duration.zero],
    );
    controller.dispose();
    expect(await pending, PaymentOutcome.paid);
    expect(store.orders, isEmpty);
  });
}
