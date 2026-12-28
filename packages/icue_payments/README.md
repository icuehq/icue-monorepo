# icue_payments

Shared Cashfree online payment flow, server verification, and receipt UI for
the Parent app.

## Adding a payment type

1. Implement `PaymentCheckout` in your feature package (taking the student at
   creation time so switching children mid-flow cannot change who is billed).
2. Mount `PaymentPage` in your feature's router, passing the checkout and a
   `summaryBuilder`.

## Native setup (per host app)

- **Android:** Cashfree ProGuard rules in `android/app/proguard-rules.pro`.
- **iOS:** UPI app schemes under `LSApplicationQueriesSchemes` in `Info.plist`.

`apps/impl` already includes both.
