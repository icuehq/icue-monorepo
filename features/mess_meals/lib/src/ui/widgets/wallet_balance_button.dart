import 'package:auth/auth.dart';
import 'package:go_router/go_router.dart';
import 'package:icue_ui/icue_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mess_meals/src/providers/meals_provider.dart';
import 'package:mess_meals/src/ui/routing/mess_meals_router.dart';
import 'package:parent_l10n/parent_l10n.dart';
import 'package:provider/provider.dart';

/// App bar entry to the wallet, with the selected student's balance.
class WalletBalanceButton extends StatefulWidget {
  const WalletBalanceButton({super.key});

  @override
  State<WalletBalanceButton> createState() => _WalletBalanceButtonState();
}

class _WalletBalanceButtonState extends State<WalletBalanceButton> {
  int? _studentId;
  bool _wasCurrent = false;
  num? _balance;

  // Runs when the student changes and when this page is shown again, e.g.
  // back from a recharge.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final id = Provider.of<ParentAuthProvider>(context).selectedStudent?.id;
    final current = ModalRoute.isCurrentOf(context) ?? true;
    if (id != _studentId) _balance = null;
    final stale = id != _studentId || !_wasCurrent;
    _studentId = id;
    _wasCurrent = current;
    if (current && stale) _load();
  }

  Future<void> _load() async {
    final id = _studentId;
    final siblings = await context.read<MealsProvider>().getSiblings(
      quietRefusal: true,
    );
    if (!mounted || id != _studentId) return;
    setState(() {
      _balance = siblings.where((s) => s.id == id).firstOrNull?.walletBalance;
    });
  }

  @override
  Widget build(BuildContext context) {
    final balance = _balance;
    if (balance == null) return const SizedBox.shrink();
    return TextButton.icon(
      onPressed: () => context.push(MessMealsRoutes.walletPath),
      style: TextButton.styleFrom(foregroundColor: Colors.white),
      icon: Icon(
        Icons.account_balance_wallet,
        semanticLabel: ParentLocalizations.of(context).rechargeWallet,
      ),
      label: Text(balance.toRupees()),
    );
  }
}
