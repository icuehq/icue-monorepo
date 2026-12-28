import 'package:auth/auth.dart';
import 'package:icue_firebase/icue_firebase.dart';
import 'package:inventory/src/models/inventory_assets.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Names of the branch's staff by ERP ID, filled by [loadStaff].
final staffNames = ValueNotifier<Map<int, String>>(const {});

(int?, int?)? _loadedFor;
Future<List<RoleUser>>? _staff;

/// Every staff member of the branch, by name. Node lists employees per role
/// only, so each role is read; kept until the user or branch changes.
/// shortcut: one call per role; use a whole-staff endpoint when Node has one.
Future<List<RoleUser>> loadStaff(AuthProvider auth) {
  final key = (auth.user?.id, auth.selectedBranch?.id ?? auth.user?.branchId);
  if (_loadedFor == key && _staff != null) return _staff!;
  _loadedFor = key;
  staffNames.value = const {};
  return _staff = () async {
    try {
      final roles = await auth.orgRoles();
      final byRole = await Future.wait([
        for (final role in roles) auth.orgEmployees(role.id),
      ]);
      final people =
          {
            for (final users in byRole)
              for (final user in users) user.id: user,
          }.values.toList()..sort(
            (left, right) => left.displayName.compareTo(right.displayName),
          );
      staffNames.value = {for (final user in people) user.id: user.displayName};
      return people;
    } catch (_) {
      _staff = null; // try again next time
      rethrow;
    }
  }();
}

/// Who holds an asset, by name once known.
String holderName(AssetCustodian holder, Map<int, String> names) {
  if (holder.type == 'department') return 'Department #${holder.personErpId}';
  final name = names[holder.personErpId];
  if (name != null && name.isNotEmpty) return name;
  final type = holder.type == 'student' ? 'Student' : 'Staff';
  return '$type #${holder.personErpId}';
}

/// Rebuilds with the holder's name, loading the staff list if needed.
class HolderName extends StatefulWidget {
  const HolderName(this.holder, {required this.builder, super.key});

  final AssetCustodian holder;
  final Widget Function(String name) builder;

  @override
  State<HolderName> createState() => _HolderNameState();
}

class _HolderNameState extends State<HolderName> {
  @override
  void initState() {
    super.initState();
    final auth = context.read<AuthProvider>();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      try {
        await loadStaff(auth);
      } catch (error, stack) {
        logError(error, stack, 'Loading staff names');
      }
    });
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: staffNames,
    builder: (context, names, _) =>
        widget.builder(holderName(widget.holder, names)),
  );
}
