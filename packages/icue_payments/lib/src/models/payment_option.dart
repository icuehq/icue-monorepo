import 'package:material_ui/material_ui.dart';
import 'package:parent_l10n/parent_l10n.dart';

/// Payment methods presented in the checkout step with their Cashfree filters.
enum PaymentOption {
  upi(
    code: 'UPI',
    icon: Icons.qr_code_2_rounded,
    recommended: true,
    paymentMethodsFilters: <String, dynamic>{
      'methods': <String, dynamic>{
        'action': 'ALLOW',
        'values': <String>['upi'],
      },
    },
  ),
  debitCard(
    code: 'DEBIT_CARD',
    icon: Icons.credit_card_rounded,
    recommended: false,
    paymentMethodsFilters: <String, dynamic>{
      'methods': <String, dynamic>{
        'action': 'ALLOW',
        'values': <String>['debit_card'],
      },
    },
  ),
  creditCard(
    code: 'CREDIT_CARD',
    icon: Icons.credit_score_rounded,
    recommended: false,
    paymentMethodsFilters: <String, dynamic>{
      'methods': <String, dynamic>{
        'action': 'ALLOW',
        'values': <String>[
          'credit_card',
          'prepaid_card',
          'corporate_credit_card',
        ],
      },
    },
  ),
  netbanking(
    code: 'NET_BANKING',
    icon: Icons.account_balance_rounded,
    recommended: false,
    paymentMethodsFilters: <String, dynamic>{
      'methods': <String, dynamic>{
        'action': 'ALLOW',
        'values': <String>['netbanking'],
      },
    },
  );

  const PaymentOption({
    required this.code,
    required this.icon,
    required this.recommended,
    required this.paymentMethodsFilters,
  });

  final String code;
  final IconData icon;
  final bool recommended;
  final Map<String, dynamic> paymentMethodsFilters;

  String localizedTitle(ParentLocalizations l10n) => switch (this) {
    PaymentOption.upi => l10n.paymentUpiTitle,
    PaymentOption.debitCard => l10n.paymentDebitTitle,
    PaymentOption.creditCard => l10n.paymentCreditTitle,
    PaymentOption.netbanking => l10n.paymentNetBankingTitle,
  };

  String localizedSubtitle(ParentLocalizations l10n) => switch (this) {
    PaymentOption.upi => l10n.paymentUpiSubtitle,
    PaymentOption.debitCard => l10n.paymentDebitSubtitle,
    PaymentOption.creditCard => l10n.paymentCreditSubtitle,
    PaymentOption.netbanking => l10n.paymentNetBankingSubtitle,
  };
}
