import 'package:auth/auth.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:icue_ui/icue_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mess_meals/src/models/wallet.dart';
import 'package:mess_meals/src/providers/meals_provider.dart';
import 'package:mess_meals/src/ui/routing/mess_meals_router.dart';
import 'package:parent_l10n/parent_l10n.dart';
import 'package:provider/provider.dart';

/// Top up the wallets of one or more siblings in a single payment.
class RechargeWalletPage extends StatefulWidget {
  const RechargeWalletPage({super.key});

  @override
  State<RechargeWalletPage> createState() => _RechargeWalletPageState();
}

class _RechargeWalletPageState extends State<RechargeWalletPage> {
  List<WalletSibling> _siblings = <WalletSibling>[];

  /// Rupees typed per sibling id.
  final Map<int, int> _amounts = <int, int>{};
  bool _loading = true;

  int get _total => _amounts.values.fold(0, (sum, amount) => sum + amount);

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final siblings = await context.read<MealsProvider>().getSiblings();
    if (!mounted) return;
    setState(() {
      _siblings = siblings;
      _loading = false;
    });
  }

  void _proceed() {
    FocusScope.of(context).unfocus();
    final topUp = WalletTopUp({
      for (final s in _siblings)
        if ((_amounts[s.id] ?? 0) > 0) s: _amounts[s.id]!,
    });
    context.push(MessMealsRoutes.paymentPath, extra: topUp);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = ParentLocalizations.of(context);
    final theme = Theme.of(context);
    return Scaffold(
      backgroundColor: theme.colorScheme.primary,
      appBar: AppBar(
        title: Text(l10n.rechargeWallet),
        actions: [
          IconButton(
            icon: const Icon(Icons.history),
            tooltip: l10n.history,
            onPressed: () => context.push(MessMealsRoutes.walletHistoryPath),
          ),
        ],
        bottom: IcueContextBar(
          label: context.watch<ParentAuthProvider>().selectedStudent?.name,
        ),
      ),
      bottomNavigationBar: DecoratedBox(
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: theme.dividerColor)),
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              spacing: 12,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      l10n.totalRechargeAmount,
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    Text(
                      _total.toRupees(),
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: _total > 0
                            ? theme.colorScheme.primary
                            : theme.colorScheme.onSurface,
                      ),
                    ),
                  ],
                ),
                IcueButton(
                  label: l10n.proceedToPay,
                  isFullWidth: true,
                  size: IcueButtonSize.large,
                  onPressed: _total == 0 ? null : _proceed,
                ),
              ],
            ),
          ),
        ),
      ),
      body: IcueSheetBody(
        loading: _loading,
        hasData: _siblings.isNotEmpty,
        emptyTitle: l10n.noStudentsFound,
        child: ListView.separated(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 24),
          itemCount: _siblings.length,
          separatorBuilder: (_, _) => const SizedBox(height: 12),
          itemBuilder: (_, index) {
            final sibling = _siblings[index];
            final amount = _amounts[sibling.id] ?? 0;
            final hasAmount = amount > 0;
            final initial = sibling.name.isNotEmpty
                ? sibling.name[0].toUpperCase()
                : '?';
            return Container(
              key: ValueKey(sibling.id),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: hasAmount
                    ? theme.colorScheme.primary.withValues(alpha: 0.04)
                    : theme.colorScheme.surface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: hasAmount
                      ? theme.colorScheme.primary
                      : theme.colorScheme.outlineVariant,
                  width: hasAmount ? 1.5 : 1,
                ),
              ),
              child: Row(
                spacing: 12,
                children: [
                  CircleAvatar(
                    radius: 20,
                    backgroundColor: hasAmount
                        ? theme.colorScheme.primary
                        : theme.colorScheme.primary.withValues(alpha: 0.1),
                    child: Text(
                      initial,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: hasAmount
                            ? theme.colorScheme.onPrimary
                            : theme.colorScheme.primary,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      spacing: 2,
                      children: [
                        Text(
                          sibling.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        if (sibling.classSection.isNotEmpty)
                          Text(
                            sibling.classSection,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        Text(
                          '${l10n.availableBalance}: ${sibling.walletBalance.toRupees()}',
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontWeight: FontWeight.w600,
                            color: theme.colorScheme.primary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(
                    width: 124,
                    child: IcueTextField(
                      initialValue: hasAmount ? '$amount' : null,
                      hintText: l10n.rechargeAmount,
                      prefixText: '₹ ',
                      keyboardType: TextInputType.number,
                      maxLength: 6,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      onChanged: (value) => setState(
                        () => _amounts[sibling.id] = int.tryParse(value) ?? 0,
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
