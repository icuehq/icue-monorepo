import 'package:go_router/go_router.dart';
import 'package:icue_payments/icue_payments.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mess_meals/src/models/meal_order.dart';
import 'package:mess_meals/src/models/wallet.dart';
import 'package:mess_meals/src/providers/meals_provider.dart';
import 'package:mess_meals/src/ui/meal_menu_page.dart';
import 'package:mess_meals/src/ui/meal_vouchers_history_page.dart';
import 'package:mess_meals/src/ui/purchase_options_page.dart';
import 'package:mess_meals/src/ui/recharge_wallet_page.dart';
import 'package:mess_meals/src/ui/select_meal_vouchers_page.dart';
import 'package:mess_meals/src/ui/student_mess_details_page.dart';
import 'package:mess_meals/src/ui/widgets/checkout_summary_card.dart';
import 'package:mess_meals/src/ui/widgets/wallet_summary_card.dart';
import 'package:parent_l10n/parent_l10n.dart';
import 'package:provider/provider.dart';

class MessMealsRoutes {
  const MessMealsRoutes._();

  /// Hub route (a menu), child of `/`.
  static const String hub = 'layout.messmeals';
  static const String hubPath = '/layout.messmeals';

  /// Children of [hub].
  static const String mealMenu = 'layout.mealmenu';
  static const String instantPurchase = 'layout.instantmealpurchase';
  static const String rechargeWallet = 'layout.rechargewallet';
  static const String rechargeWalletPath = '$hubPath/$rechargeWallet';
  static const String _purchase =
      '/layout.messmeals/layout.instantmealpurchase';

  /// Children of [instantPurchase].
  static const String options = 'options';
  static const String optionsPath = '$_purchase/options';

  /// Children of [options].
  static const String selectVouchers = 'select-meal-vouchers';
  static const String history = 'meal-vouchers-history';
  static const String payment = 'meal-payment';
  static const String selectVouchersPath = '$optionsPath/$selectVouchers';
  static const String historyPath = '$optionsPath/$history';
  static const String paymentPath = '$optionsPath/$payment';
}

/// Mount as children of the Mess & Meals hub route. [MealSelection] or
/// [WalletTopUp] goes to payment.
List<RouteBase> messMealsHubRoutes() => [
  GoRoute(
    name: 'meal-menu-page',
    path: MessMealsRoutes.mealMenu,
    builder: (_, _) => const MealMenuPage(),
  ),
  GoRoute(
    name: 'recharge-wallet-page',
    path: MessMealsRoutes.rechargeWallet,
    builder: (_, _) => const RechargeWalletPage(),
  ),
  GoRoute(
    name: 'instant-meal-purchase-page',
    path: MessMealsRoutes.instantPurchase,
    builder: (_, _) => const StudentMessDetailsPage(),
    routes: [
      GoRoute(
        name: 'Meal Purchase Options',
        path: MessMealsRoutes.options,
        builder: (_, _) => const PurchaseOptionsPage(),
        routes: [
          GoRoute(
            name: 'Select Meal Vourchers',
            path: MessMealsRoutes.selectVouchers,
            builder: (_, _) => const SelectMealVouchersPage(),
          ),
          GoRoute(
            name: 'Meal Vourchers History',
            path: MessMealsRoutes.history,
            builder: (_, _) => const MealVouchersHistoryPage(),
          ),
          GoRoute(
            name: 'Meal Payment',
            path: MessMealsRoutes.payment,
            builder: (context, state) =>
                _buildPaymentPage(context, state.extra),
          ),
        ],
      ),
    ],
  ),
];

Widget _buildPaymentPage(BuildContext context, Object? extra) {
  final l10n = ParentLocalizations.of(context);
  final meals = context.read<MealsProvider>();
  final student = meals.student;

  return switch (extra) {
    final MealSelection selection => PaymentPage(
      checkout: meals.voucherCheckout(selection)!,
      contextLabel: student?.name,
      receiptRows: [
        if (student != null) ...[
          (l10n.studentNameLabel, student.name),
          if (student.admissionNumber.isNotEmpty)
            (l10n.admissionNoLabel, student.admissionNumber),
        ],
      ],
      successActionLabel: l10n.viewMyMealPasses,
      onSuccessAction: () => context.go(MessMealsRoutes.hubPath),
      onHistoryAction: () => context.go(MessMealsRoutes.historyPath),
      onCloseSuccess: () => context.go('/'),
      summaryBuilder: (charges, selectedOption, chargesReady) {
        final order = meals.buildOrder(selection);
        final selectedCharge = charges?.chargeForMethod(selectedOption.code);
        final baseAmount =
            selectedCharge?.amount ??
            charges?.amount ??
            selection.totalFor(meals.config?.messConfig.vouchers ?? const []);
        final convFee =
            selectedCharge?.convenienceFee ?? charges?.convenienceFee ?? 0;
        final showConvFee =
            selectedCharge?.showConvenienceFee ??
            charges?.showConvenienceFee ??
            false;
        final effectivePayable =
            selectedCharge?.total ?? charges?.total ?? baseAmount;
        return CheckoutSummaryCard(
          baseVoucherAmount: baseAmount,
          convenienceFee: convFee,
          showConvenienceFee: showConvFee,
          feeKnown: chargesReady,
          effectivePayableAmount: effectivePayable,
          selectedOptionTitle: selectedOption.localizedTitle(l10n),
          daysEligible: order?.daysEligible ?? const <DaysEligible>[],
          datesApplied: order?.datesApplied ?? const <Map<String, dynamic>>[],
          selectedVouchers: selection.datesByVoucher,
          student: student,
        );
      },
    ),
    final WalletTopUp topUp => PaymentPage(
      checkout: meals.walletCheckout(topUp)!,
      contextLabel: student?.name,
      successMessage: l10n.walletRecharged,
      earlierPaidMessage: l10n.earlierTopUpPaid,
      onCloseSuccess: () => context.go('/'),
      summaryBuilder: (charges, selectedOption, _) {
        final selectedCharge = charges?.chargeForMethod(selectedOption.code);
        final convFee =
            selectedCharge?.convenienceFee ?? charges?.convenienceFee ?? 0;
        final showConvFee =
            selectedCharge?.showConvenienceFee ??
            charges?.showConvenienceFee ??
            false;
        final effectivePayable =
            selectedCharge?.total ?? charges?.total ?? topUp.total;
        return WalletSummaryCard(
          topUp: topUp,
          convenienceFee: showConvFee ? convFee : 0,
          total: effectivePayable,
        );
      },
    ),
    _ => throw ArgumentError.value(
      extra,
      'extra',
      'Expected MealSelection or WalletTopUp',
    ),
  };
}
