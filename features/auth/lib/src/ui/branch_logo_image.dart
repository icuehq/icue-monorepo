import 'package:auth/src/models/branch_logo.dart';
import 'package:auth/src/providers/auth_provider.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// The current branch's logo, [size] high and as wide as its own ratio needs;
/// [fallback] while loading or when there is none.
class BranchLogoImage extends StatelessWidget {
  const BranchLogoImage({
    this.size = 48,
    this.fallback = const Icon(Icons.school_rounded),
    super.key,
  });

  final double size;
  final Widget fallback;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: size,
    child: FutureBuilder<BranchLogo?>(
      future: context.watch<AuthProvider>().branchLogo(),
      builder: (_, snapshot) {
        final bytes = snapshot.data?.bytes;
        if (bytes == null) {
          return SizedBox.square(dimension: size, child: fallback);
        }
        return Image.memory(
          bytes,
          semanticLabel: snapshot.data?.name,
          fit: BoxFit.contain,
          errorBuilder: (_, _, _) =>
              SizedBox.square(dimension: size, child: fallback),
        );
      },
    ),
  );
}
