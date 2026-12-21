import 'package:api_client/api_client.dart';
import 'package:auth/auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icue_payments/icue_payments.dart';
import 'package:icue_ui/icue_ui.dart';
import 'package:material_ui/material_ui.dart' show DateTimeRange;
import 'package:mess_meals/src/models/meal_order.dart';
import 'package:mess_meals/src/models/meals_config.dart';
import 'package:mess_meals/src/models/voucher_date_rules.dart';
import 'package:mess_meals/src/models/wallet.dart';
import 'package:mess_meals/src/services/mess_meals_service.dart';

MessConfig _config({
  int eligible = 2,
  int buyDays = 14,
  bool satHoliday = false,
  bool includeHolidays = false,
  String sameDayCutoff = '',
  bool dayBefore = false,
  String? dayBeforeCutoff,
}) => MessConfig(
  vouchers: const [
    MealVoucher(id: 'L', displayName: 'Lunch', price: 50, types: ['Lunch']),
    MealVoucher(
      id: 'LS',
      displayName: 'Lunch+Snack',
      price: 80,
      types: ['Lunch', 'Snack'],
    ),
  ],
  daysForBuyVoucher: buyDays,
  voucherEligibleDays: eligible,
  todayBuyBeforeTime: sameDayCutoff,
  isSaturdayHoliday: satHoliday,
  includeHolidays: includeHolidays,
  buyDayBefore: dayBefore,
  dayBeforeCutoffTime: dayBeforeCutoff,
);

class _FakeApiClient extends Fake implements ApiClient {
  @override
  T parse<T>(Response<dynamic> response, T Function(dynamic data) fromJson) =>
      fromJson(response.data);

  int status = 200;
  dynamic body;

  /// Answers for particular paths; the others get [body].
  final bodies = <String, dynamic>{};
  String? lastPath;
  final paths = <String>[];
  Map<String, dynamic>? lastData;
  final shown = <String>[];

  @override
  void Function(String message)? get onShowErrorMessage => shown.add;

  @override
  Future<Response<T>> post<T>(
    String path, {
    dynamic data,
    Map<String, dynamic>? headers,
    Map<String, dynamic>? queryParameters,
    Options? options,
    CancelToken? cancelToken,
  }) async {
    lastPath = path;
    paths.add(path);
    lastData = data as Map<String, dynamic>?;
    return Response<T>(
      data: (bodies[path] ?? body) as T,
      statusCode: status,
      requestOptions: RequestOptions(path: path),
    );
  }
}

ParentStudent _student() => ParentStudent.fromJson({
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

void main() {
  group('MealOrder.skippedDays', () {
    // 2026-03-02 is a Monday.
    final monday = DateTime(2026, 3, 2);

    test('no skips on plain weekdays', () {
      expect(
        MealOrder.skippedDays(
          start: monday,
          config: _config(),
          holidays: {},
          purchased: {},
        ),
        0,
      );
    });

    test('Sunday and a holiday are skipped, Saturday only when a holiday', () {
      // Friday start, 2 eligible days: Sat (kept), Sun (skip), Mon (kept).
      final friday = DateTime(2026, 3, 6);
      expect(
        MealOrder.skippedDays(
          start: friday,
          config: _config(),
          holidays: {},
          purchased: {},
        ),
        1,
      );
      // With Saturday a holiday: Sat skip, Sun skip, Mon, Tue.
      expect(
        MealOrder.skippedDays(
          start: friday,
          config: _config(satHoliday: true),
          holidays: {},
          purchased: {},
        ),
        2,
      );
      // Monday holiday on top of a plain weekend.
      expect(
        MealOrder.skippedDays(
          start: friday,
          config: _config(),
          holidays: {DateTime(2026, 3, 9)},
          purchased: {},
        ),
        2,
      );
    });

    test('purchased days skip even when holidays are included', () {
      expect(
        MealOrder.skippedDays(
          start: monday,
          config: _config(includeHolidays: true),
          holidays: {},
          purchased: {DateTime(2026, 3, 3)},
        ),
        1,
      );
    });
  });

  test(
    'MealOrder.build makes one line per voucher and an end date per type',
    () {
      final order = MealOrder.build(
        selection: MealSelection({
          'LS': [DateTime(2026, 3, 3), DateTime(2026, 3, 2)],
        }),
        config: _config(),
        holidays: {},
        purchased: {},
      );
      final line = order.daysEligible.single;
      expect(line.days, 2);
      expect(line.amount, 160);
      expect(line.effectiveDate, '03/02/2026');
      expect(line.toJson()['Type'], ['Lunch', 'Snack']);
      // 2 dates x 2 types, each valid for 2 working days.
      expect(order.datesApplied, hasLength(4));
      expect(order.datesApplied.first, {
        'Type': 'Lunch',
        'Date': '03/02/2026',
        'EndDate': '03/03/2026',
      });
    },
  );

  group('VoucherDateRules', () {
    final holiday = [const MealHoliday(name: 'Fest', date: '03/05/2026')];
    final bought = [
      const PurchasedVoucher(date: '03/04/2026', types: ['Lunch']),
      const PurchasedVoucher(date: '03/06/2026', types: ['Snack']),
    ];

    VoucherDateRules rules(MessConfig config, DateTime now) => VoucherDateRules(
      config: config,
      holidays: holiday,
      purchased: bought,
      voucherTypes: const ['Lunch'],
      now: now,
    );

    test('filters weekends, holidays and days bought for the same type', () {
      final r = rules(_config(buyDays: 7), DateTime(2026, 3, 2, 9));
      expect(r.isSelectable(DateTime(2026, 3, 3)), isTrue);
      expect(r.isSelectable(DateTime(2026, 3, 4)), isFalse); // bought (Lunch)
      expect(r.isSelectable(DateTime(2026, 3, 5)), isFalse); // holiday
      expect(r.isSelectable(DateTime(2026, 3, 6)), isTrue); // bought Snack only
      expect(r.isSelectable(DateTime(2026, 3, 8)), isFalse); // Sunday
      expect(r.isSelectable(DateTime(2026, 3, 10)), isFalse); // out of range
    });

    test('same-day cutoff closes today after the time', () {
      final config = _config(sameDayCutoff: '10:00');
      expect(
        rules(
          config,
          DateTime(2026, 3, 2, 9, 59),
        ).isSelectable(DateTime(2026, 3, 2)),
        isTrue,
      );
      expect(
        rules(
          config,
          DateTime(2026, 3, 2, 10),
        ).isSelectable(DateTime(2026, 3, 2)),
        isFalse,
      );
    });

    test('day-before mode closes today, and tomorrow after the cutoff', () {
      final config = _config(dayBefore: true, dayBeforeCutoff: '18:00');
      final early = rules(config, DateTime(2026, 3, 2, 12));
      expect(early.isSelectable(DateTime(2026, 3, 2)), isFalse);
      expect(early.isSelectable(DateTime(2026, 3, 3)), isTrue);
      final late = rules(config, DateTime(2026, 3, 2, 18, 30));
      expect(late.isSelectable(DateTime(2026, 3, 3)), isFalse);
      expect(late.mode, CutoffMode.dayBefore);
    });

    test('availableDates lists every pickable day in order', () {
      final r = rules(_config(buyDays: 4), DateTime(2026, 3, 2, 9));
      expect(r.availableDates, [
        DateTime(2026, 3, 2),
        DateTime(2026, 3, 3),
        DateTime(2026, 3, 6),
      ]);
    });
  });

  test(
    'StudentMessConfig hides vouchers whose meals the student already has',
    () {
      const student = StudentMessConfig(
        isAnnualMessOpted: true,
        messTypes: ['Lunch'],
      );
      expect(student.buyable(_config().vouchers), isEmpty);
      const other = StudentMessConfig(isAnnualMessOpted: false, messTypes: []);
      expect(other.buyable(_config().vouchers), hasLength(2));
    },
  );

  group('MessMealsService', () {
    test('wallet recharge filters, rows and paging', () async {
      final api = _FakeApiClient()
        ..body = <String, dynamic>{
          'metadata': [
            {'total': 4},
          ],
          'data': [
            {
              'Id': 1488,
              'ReferenceId': 'REF_1',
              'Students': [
                {'Id': 39880, 'Name': 'Mani', 'Amount': 50},
              ],
              'ConvenienceFee': 10,
              'PaymentStatus': 'Completed',
              'PaymentDate': '2026-12-12T13:48:42.471Z',
              'SubAmount': 50,
              'Amount': 60,
            },
          ],
          'err': false,
        };
      api.bodies['/v2.0/getSiblings'] = {
        'data': [
          {'Id': 35094},
          {'Id': 40711},
        ],
      };
      final service = MessMealsService(api);
      final page = await service.getWalletRecharges(
        _student(),
        RechargeFilter.month(DateTime(2026, 12, 13)),
        page: 1,
        pageSize: 2,
      );
      expect(api.lastPath, '/v2.0/fetchUserWalletPayments');
      expect(api.lastData, containsPair('PersonIds', [35094, 40711]));
      expect(api.lastData, containsPair('ReportMode', 'bymonth'));
      expect(api.lastData, containsPair('Month', 12));
      expect(api.lastData, containsPair('Year', 2026));
      expect(api.lastData, isNot(contains('PaymentStatusCode')));
      expect(page?.hasMore, isTrue);
      final payment = page!.items.single;
      expect(payment.paidAt, DateTime(2026, 12, 12, 13, 48, 42, 471));
      expect(payment.amount, 60);
      expect(payment.subAmount, 50);
      expect(payment.convenienceFee, 10);
      expect(payment.students.single.name, 'Mani');
      expect(payment.students.single.amount, 50);

      api.paths.clear();
      await service.getWalletRecharges(
        _student(),
        RechargeFilter.month(DateTime(2026, 12, 13)),
        page: 2,
      );
      expect(api.paths, ['/v2.0/fetchUserWalletPayments']);

      final range = RechargeFilter(
        period: IcueFilterResult.byRange(
          DateTimeRange(
            start: DateTime(2026, 12, 11),
            end: DateTime(2026, 12, 14),
          ),
        ),
        status: RechargeStatus.completed,
      ).toJson();
      expect(range, {
        'ReportMode': 'byperiod',
        'FromDate': '12/11/2026',
        'ToDate': '12/14/2026',
        'PaymentStatusCode': 'PYMT_CPLT',
      });
    });

    test('createVoucherOrder maps ConvFee to ConvenienceFee and keeps fixed fields', () async {
      final api = _FakeApiClient()
        ..body = {'OrderId': 'o1', 'paymentSessionId': 's1'};
      final session = await MessMealsService(api).createVoucherOrder(
        student: _student(),
        order: const MealOrder(daysEligible: [], datesApplied: []),
        amount: 100,
        convenienceFeeEnabled: true,
        charge: const PaymentCharges(
          amount: 100,
          convenienceFee: 3,
          showConvenienceFee: true,
          vendorAmount: 2,
          total: 103,
        ).forOption(PaymentOption.upi),
        paymentMethod: 'UPI',
      );
      expect(session?.orderId, 'o1');
      expect(session?.sessionId, 's1');
      final body = api.lastData!;
      expect(body['ConvenienceFee'], 3);
      expect(body.containsKey('ConvFee'), isFalse);
      expect(body['OrderAmount'], 103);
      expect(body['FeeType'], 'Mess Voucher');
      expect(body['StandardType'], 'STUDENT');
      expect(body['StudentId'], 4);
      expect(body['AdmissionNumber'], 'A-9');
    });

    test('createVoucherOrder without charges sends the plain amount', () async {
      final api = _FakeApiClient()
        ..body = {'OrderId': 'o', 'paymentSessionId': 's'};
      await MessMealsService(api).createVoucherOrder(
        student: _student(),
        order: const MealOrder(daysEligible: [], datesApplied: []),
        amount: 100,
        convenienceFeeEnabled: false,
        charge: null,
        paymentMethod: 'UPI',
      );
      expect(api.lastData!['Amount'], 100);
      expect(api.lastData!['OrderAmount'], 100);
      expect(api.lastData!['IsShowConvCharges'], isFalse);
      expect(api.lastData!['ConvenienceFee'], 0);
    });

    test('a non-200 answer shows its message and yields null', () async {
      final api = _FakeApiClient()
        ..status = 202
        ..body = {'message': 'Closed today'};
      final config = await MessMealsService(api).getMealsConfig(_student());
      expect(config, isNull);
      expect(api.shown, ['Closed today']);
    });

    test('mess config refusal is silent', () async {
      final api = _FakeApiClient()
        ..status = 202
        ..body = {'message': 'Mess config details not found'};
      expect(
        await MessMealsService(api).getStudentMessConfig(_student()),
        isNull,
      );
      expect(api.shown, isEmpty);
    });

    test('getPurchases reports more pages only for a full page', () async {
      final api = _FakeApiClient()
        ..body = {
          'data': [
            {'Id': 1, 'PaymentStatus': 'Completed'},
            {'Id': 2, 'PaymentStatus': 'Failed'},
          ],
        };
      final service = MessMealsService(api);
      expect(
        (await service.getPurchases(_student(), page: 1, pageSize: 2))?.hasMore,
        isTrue,
      );
      expect(
        (await service.getPurchases(_student(), page: 2, pageSize: 3))?.hasMore,
        isFalse,
      );
    });

    test('createVoucherOrder sends selected payment method, charge breakdown and filters', () async {
      final api = _FakeApiClient()
        ..body = {'OrderId': 'o2', 'paymentSessionId': 's2'};
      const upiCharge = PaymentMethodCharge(
        amount: 450,
        showConvenienceFee: false,
        vendorAmount: 450,
        convenienceFee: 0,
        total: 450,
        methodCode: 'UPI',
      );
      const filters = <String, dynamic>{
        'methods': <String, dynamic>{
          'action': 'ALLOW',
          'values': <String>['upi'],
        },
      };
      final session = await MessMealsService(api).createVoucherOrder(
        student: _student(),
        order: const MealOrder(daysEligible: [], datesApplied: []),
        amount: 450,
        convenienceFeeEnabled: true,
        charge: upiCharge,
        paymentMethodsFilters: filters,
        paymentMethod: 'UPI',
      );
      expect(session?.orderId, 'o2');
      expect(session?.sessionId, 's2');
      final body = api.lastData!;
      expect(body['PymntMethod'], 'UPI');
      expect(body['Amount'], 450);
      expect(body['ConvenienceFee'], 0);
      expect(body['TotalAmt'], 450);
      expect(body['OrderAmount'], 450);
      expect(body['PaymentMethodsFilters'], filters);
    });

    test('createVoucherOrder without an order id yields no session', () async {
      final api = _FakeApiClient()..body = {'paymentSessionId': 's1'};
      final session = await MessMealsService(api).createVoucherOrder(
        student: _student(),
        order: const MealOrder(daysEligible: [], datesApplied: []),
        amount: 100,
        convenienceFeeEnabled: false,
        charge: null,
        paymentMethod: 'UPI',
      );
      expect(session, isNull);
    });

    test(
      'a 200 answer with err: true shows its message and yields null',
      () async {
        final api = _FakeApiClient()
          ..status = 200
          ..body = {'err': true, 'message': 'Invalid amount'};
        final charges = await MessMealsService(api)
            .fetchVoucherCharges(_student(), 10);
        expect(charges, isNull);
        expect(api.shown, ['Invalid amount']);
      },
    );

    test('refreshOrderStatus returns Status string when present', () async {
      final api = _FakeApiClient()..body = {'Status': 'PAID'};
      final status = await MessMealsService(api)
          .voucherOrderStatus(_student(), 'order_123');
      expect(status, 'PAID');
    });
  });

  test('PaymentCharges parses PymntMethods and resolves forOption', () {
    final charges = PaymentCharges.fromJson(const <String, dynamic>{
      'err': false,
      'message': 'Charges Details',
      'Amount': 450,
      'IsShowConvCharges': true,
      'VndrAmount': 450,
      'ConvFee': 20,
      'TotalAmt': 470,
      'PymntMethod': 'ALL',
      'PymntMethods': <Map<String, dynamic>>[
        <String, dynamic>{
          'Amount': 450,
          'IsShowConvCharges': true,
          'VndrAmount': 450,
          'ConvFee': 30,
          'TotalAmt': 480,
          'PymntMethod': 'DEBIT_CARD',
        },
        <String, dynamic>{
          'Amount': 450,
          'IsShowConvCharges': false,
          'VndrAmount': 450,
          'ConvFee': 0,
          'TotalAmt': 450,
          'PymntMethod': 'UPI',
        },
        <String, dynamic>{
          'Amount': 450,
          'IsShowConvCharges': true,
          'VndrAmount': 450,
          'ConvFee': 20,
          'TotalAmt': 470,
          'PymntMethod': 'CREDIT_CARD',
        },
        <String, dynamic>{
          'Amount': 450,
          'IsShowConvCharges': true,
          'VndrAmount': 450,
          'ConvFee': 20,
          'TotalAmt': 470,
          'PymntMethod': 'NET_BANKING',
        },
      ],
    });

    expect(charges.amount, 450);
    expect(charges.convenienceFee, 20);
    expect(charges.total, 470);
    expect(charges.paymentMethods, hasLength(4));

    final cc = charges.forOption(PaymentOption.creditCard);
    expect(cc.convenienceFee, 20);
    expect(cc.total, 470);
    expect(cc.showConvenienceFee, isTrue);

    final dc = charges.forOption(PaymentOption.debitCard);
    expect(dc.convenienceFee, 30);
    expect(dc.total, 480);
    expect(dc.showConvenienceFee, isTrue);

    final nb = charges.forOption(PaymentOption.netbanking);
    expect(nb.convenienceFee, 20);
    expect(nb.total, 470);
    expect(nb.showConvenienceFee, isTrue);

    final upi = charges.forOption(PaymentOption.upi);
    expect(upi.convenienceFee, 0);
    expect(upi.total, 450);
    expect(upi.showConvenienceFee, isFalse);

    // Without a per-method breakdown the overall one applies.
    final overall = const PaymentCharges(
      amount: 200,
      convenienceFee: 5,
      showConvenienceFee: true,
      vendorAmount: 200,
      total: 205,
    ).forOption(PaymentOption.upi);
    expect(overall.total, 205);
    expect(overall.methodCode, 'UPI');
  });

  group('wallet top-up', () {
    const sibling = WalletSibling(
      id: 4,
      uid: 'u',
      name: 'Asha',
      standard: 'class 1',
      section: 'A',
      academicYear: '2025-2026',
      primaryContact: 9876543210,
      secondaryContact: 9876543211,
      admissionNumber: 'A1',
    );
    const charge = PaymentMethodCharge(
      amount: 200,
      showConvenienceFee: true,
      vendorAmount: 200,
      convenienceFee: 15,
      total: 215,
      methodCode: 'UPI',
    );

    Future<PaymentSession?> topUp(_FakeApiClient api) =>
        MessMealsService(api).createTopUpOrder(
          student: _student(),
          topUp: const WalletTopUp({sibling: 200}),
          charge: charge,
          paymentMethod: 'UPI',
        );

    test('parses siblings from /v2.0/getSiblings', () async {
      final api = _FakeApiClient()
        ..body = {
          'err': false,
          'message': 'Siblings Data Found',
          'data': [
            {
              'Id': 39240,
              'UID': 'stu_d8as4d2mklgeqn1xe',
              'Name': 'Bhuvana R3',
              'Standard': 'class 1',
              'Section': 'A',
              'AcademicYear': '2023-2024',
              'PrimaryContact': 9876543210,
              'SecondaryContact': 9876543211,
              'AdmissionNumber': '13SADAS',
              'WalletBalAmt': 1502,
            },
          ],
        };
      final siblings = await MessMealsService(api).getSiblings(_student());
      expect(api.lastPath, '/v2.0/getSiblings');
      expect(siblings, hasLength(1));
      final s = siblings!.single;
      expect(s.id, 39240);
      expect(s.uid, 'stu_d8as4d2mklgeqn1xe');
      expect(s.name, 'Bhuvana R3');
      expect(s.standard, 'class 1');
      expect(s.section, 'A');
      expect(s.classSection, 'class 1 - A');
      expect(s.academicYear, '2023-2024');
      expect(s.primaryContact, 9876543210);
      expect(s.secondaryContact, 9876543211);
      expect(s.admissionNumber, '13SADAS');
      expect(s.walletBalance, 1502);
    });

    test('sends the siblings back with their amounts', () async {
      final api = _FakeApiClient()
        ..body = {'OrderId': 'o1', 'paymentSessionId': 's1'};
      expect((await topUp(api))!.orderId, 'o1');
      expect(api.lastPath, '/v2.0/walletTopUp');
      expect(api.lastData, containsPair('OrderAmount', 215));
      expect(api.lastData, containsPair('ConvenienceFee', 15));
      expect(api.lastData!['Students'], [
        {
          'Id': 4,
          'UID': 'u',
          'Name': 'Asha',
          'Standard': 'class 1',
          'Section': 'A',
          'AcademicYear': '2025-2026',
          'PrimaryContact': 9876543210,
          'SecondaryContact': 9876543211,
          'AdmissionNumber': 'A1',
          'Amount': 200,
        },
      ]);
    });

    test('does not start a payment without an order id', () async {
      final api = _FakeApiClient()..body = {'paymentSessionId': 's1'};
      expect(await topUp(api), isNull);
    });
  });
}
