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
        bottom: IcueContextBar(
          label: context.watch<ParentAuthProvider>().selectedStudent?.name,
        ),
      ),
      bottomNavigationBar: SafeArea(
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
                      color: theme.colorScheme.onPrimary,
                    ),
                  ),
                  Text(
                    _total.toRupees(),
                    style: theme.textTheme.titleLarge?.copyWith(
                      color: theme.colorScheme.onPrimary,
                    ),
                  ),
                ],
              ),
              IcueButton(
                label: l10n.proceedToPay,
                isFullWidth: true,
                size: IcueButtonSize.large,
                variant: IcueButtonVariant.secondary,
                onPressed: _total == 0 ? null : _proceed,
              ),
            ],
          ),
        ),
      ),
      body: IcueSheetBody(
        loading: _loading,
        child: !_loading && _siblings.isEmpty
            ? Center(child: Text(l10n.noStudentsFound))
            : ListView.separated(
                padding: const EdgeInsets.all(16),
                itemCount: _siblings.length,
                separatorBuilder: (_, _) => const Divider(),
                itemBuilder: (_, index) {
                  final sibling = _siblings[index];
                  return Row(
                    key: ValueKey(sibling.id),
                    spacing: 12,
                    children: [
                      Expanded(
                        child: ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(sibling.name),
                          subtitle: Text(sibling.classSection),
                        ),
                      ),
                      SizedBox(
                        width: 130,
                        child: IcueTextField(
                          initialValue: _amounts[sibling.id]?.toString(),
                          hintText: l10n.rechargeAmount,
                          prefixText: '₹ ',
                          keyboardType: TextInputType.number,
                          maxLength: 6,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                          ],
                          onChanged: (value) => setState(
                            () =>
                                _amounts[sibling.id] = int.tryParse(value) ?? 0,
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
      ),
    );
  }
}
