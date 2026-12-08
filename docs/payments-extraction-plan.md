# Plan: extract payments into `packages/icue_payments`

Status: **proposed, not started** (written for branch `mess-payment-option`).

## 1. Goal

Move the online payment flow out of `features/mess_meals` into its own package,
so any feature can take a payment by describing *what* is being paid for, without
copying the gateway, verification or result screens.

It must be a package, not a feature: features may depend on packages, but not
freely on each other.

### Why now

- Two payment types already share one page: meal vouchers and wallet top-up.
- They are told apart by `wallet: true/false` switches in `MealsProvider` and
  `MealPaymentPage`. A third type would not fit.

No other feature takes online payments today (School Connect only lists past
event payments, and the Payments tile is a web link).

### Not in scope

- Changing any API, request body or screen design.
- Supporting a gateway other than Cashfree.
- Using payments in an app other than the Parent app.

## 2. Boundary

| Moves to `icue_payments` | Stays in `mess_meals` |
|---|---|
| Cashfree launch and callbacks | API calls and request bodies |
| Server verification and retries | Voucher dates and order building |
| Unfinished order store and warning | Sibling list and amount entry |
| Payment methods and fee models | Voucher and wallet summary cards |
| Checkout, loading, pending, failure and receipt screens | Routes and what happens after success |

The package must not depend on any feature, including `auth`. It never sees a
`ParentStudent`.

Allowed dependencies: `api_client` (environment, `ApiException`),
`local_storage`, `icue_ui`, `icue_firebase` (Crashlytics), `parent_l10n`,
`flutter_cashfree_pg_sdk`, `confetti`, `injectable`.

## 3. Design

### 3.1 The one interface

Each kind of payment implements this, and the package runs the flow:

```dart
abstract class PaymentCheckout {
  /// Where an unfinished order is remembered, e.g. `meal-39460`.
  String get orderKey;

  /// Amount before any convenience fee.
  num get amount;

  /// False when the school charges no fee, so none is looked up.
  bool get hasFees;

  Future<PaymentCharges?> fetchCharges();

  /// Null when the server refuses or sends no order id.
  Future<PaymentSession?> createOrder(
    PaymentOption option,
    PaymentCharges? charges,
  );

  /// The server's raw status of the order.
  Future<String?> orderStatus(String orderId);
}
```

An implementation takes the student when it is created, so changing the selected
child during a payment cannot change who is billed or verified.

`mess_meals` provides two:

| Class | Fees | Order | Status |
|---|---|---|---|
| `MealVoucherCheckout` | `calcMealVoucherCharges` | `messPaymentCheckOut` | `messOrderStatus` |
| `WalletTopUpCheckout` | `calcChargesByAmt` | `walletTopUp` | `walletTopUpStatus` |

### 3.2 What the caller passes to the page

```dart
PaymentPage(
  checkout: checkout,
  summary: (charge) => WalletSummaryCard(...),
  contextLabel: studentName,          // app bar
  receiptRows: [(label, value), ...], // extra lines on the receipt
  successMessage: l10n.walletRecharged,
  successAction: null,                // e.g. "View my meal passes"
  historyAction: null,                // shown while pending
);
```

The package ships no routes. Each feature mounts `PaymentPage` in its own router.

### 3.3 Controller

`PaymentController` (a `ChangeNotifier`, one per open payment page—never a
singleton) takes over from `MealsProvider`: fee loading, ignoring late fee
answers, order creation, verification with retries, and the unfinished order
check.

Rules it must keep, because money depends on them:

1. Only the server's status decides the outcome, never the gateway callback.
2. An unknown status is "pending", never "unpaid".
3. Paying stays disabled until the payable total is known.
4. An unfinished order is checked, and the parent warned, before a new one.
5. Verification still runs if the page is closed mid-payment: `verifyOrder`
   finishes and clears `PendingOrderStore` even after `dispose()`, and
   `PaymentController` guards `notifyListeners()` against `_disposed`.

### 3.4 Package layout

```text
packages/icue_payments/
  lib/icue_payments.dart            # the only import for callers
  lib/src/models/                   # outcome, session, charges, option
  lib/src/services/                 # pending_order_store, cashfree_gateway
  lib/src/providers/                # payment_controller
  lib/src/ui/payment_page.dart
  lib/src/ui/widgets/
  lib/src/di/                       # injectable micro-package module
  test/
```

### 3.5 Where today's files go

| Now in `features/mess_meals/lib/src` | Becomes |
|---|---|
| `models/payment_outcome.dart` | moves as is |
| `models/voucher_purchase.dart`: `MealCharges`, `PaymentMethodCharge`, `PaymentSession` | `PaymentCharges`, `PaymentMethodCharge`, `PaymentSession` |
| `services/pending_order_store.dart` | moves; keyed by `orderKey` (keep box `messPendingOrder-v1` unless unreleased, then `pendingOrder-v1`) |
| `providers/meals_provider.dart`: fees, checkout, verification | `PaymentController` and the two checkouts |
| `ui/meal_payment_page.dart` | `PaymentPage` and `cashfree_gateway.dart` |
| `ui/widgets/checkout_step_view.dart` | moves; the summary card is passed in |
| `ui/widgets/payment_method_selector.dart` | moves as is |
| `ui/widgets/payment_result_cards.dart` (650 lines) | moves; split into loading, success, failure |
| `ui/widgets/payment_pending_card.dart`, `payment_step_indicator.dart`, `payment_status_switcher.dart` | move |
| `ui/widgets/earlier_payment_dialog.dart` | moves; replace `wallet` switch with generic copy |
| `ui/widgets/checkout_summary_card.dart`, `wallet_summary_card.dart` | stay |

Delete on the way:

- `ui/meal_purchase_summary_page.dart` and its route in `mess_meals_router.dart`:
  nothing opens it. Confirm before deleting.
- The `session` input of `MealPaymentPage` and its fallback branch in
  `mess_meals_router.dart`: nothing passes it.

## 4. Phases

Each phase leaves the app working and ends with:

```bash
melos run lint
```

```bash
melos run format:check
```

```bash
melos run test
```

```bash
melos run errors:check
```

### Before starting

- [ ] Pay for a meal voucher in the Cashfree sandbox on Android and iOS, and note
      the result. This is the baseline to compare against.

### Phase 1: core, no screen changes

- [ ] Create the package; add it to the root `workspace:` list.
- [ ] Add its micro-package module to `apps/impl/lib/di/injection.dart`, then
      `melos run gen`.
- [ ] Move the models and `PendingOrderStore`.
- [ ] Add `PaymentCheckout` and `PaymentController`, with the verification and fee
      tests from `meals_payment_test.dart`.
- [ ] `MealsProvider` uses the package types.

### Phase 2: screens

- [ ] Add `MealVoucherCheckout` and `WalletTopUpCheckout`.
- [ ] Move the page and widgets; split `payment_result_cards.dart` (over 500 lines).
- [ ] Remove every `wallet` switch and the payment code left in `MealsProvider`.
- [ ] Delete the unused code listed above.
- [ ] Repeat the sandbox payment from the baseline.

### Phase 3: cleanup

- [ ] Remove `flutter_cashfree_pg_sdk` and `confetti` from `mess_meals` if unused.
- [ ] Add the package to `AGENTS.md`, with the rule that only `icue_payments`
      depends on Cashfree.
- [ ] Add a short `README.md` to the package: how to add a payment type, and the
      native setup below.

## 5. Native setup (stays in each app)

A package cannot carry these. A new app that takes payments must add them:

- Android: the Cashfree rules in `android/app/proguard-rules.pro`.
- iOS: the UPI app schemes under `LSApplicationQueriesSchemes` in `Info.plist`.

`apps/impl` already has both.

## 6. Risks

| Risk | Handling |
|---|---|
| A moved flow behaves differently with real money | Keep the five rules in 3.3 covered by tests; compare sandbox payments before and after |
| Wallet payment cannot be tested end to end | `walletTopUp` returns no order id yet; the backend must add it |
| Renaming the order box forgets unfinished orders | Acceptable only if this branch is unreleased; otherwise keep the current box name |
| Strings come from `parent_l10n` | Fine for the Parent app; move them if another app needs payments |

## 7. Open questions

1. Has any build with `messPendingOrder-v1` reached parents?
2. Is `meal_purchase_summary_page.dart` kept for a planned screen?
3. Which payment comes next (events, fees)? Check it fits `PaymentCheckout`
   before phase 2.
