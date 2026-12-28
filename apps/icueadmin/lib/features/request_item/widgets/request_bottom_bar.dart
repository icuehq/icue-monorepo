import 'package:icue_ui/icue_ui.dart';
import 'package:material_ui/material_ui.dart';

/// Under the catalog on phones once something is added: the one next step.
class RequestBottomBar extends StatelessWidget {
  const RequestBottomBar({
    required this.itemCount,
    required this.onReview,
    super.key,
  });

  final int itemCount;
  final VoidCallback onReview;

  @override
  Widget build(BuildContext context) => IcueButton(
    label:
        'Next: send request ($itemCount ${itemCount == 1 ? 'item' : 'items'})',
    trailingIcon: Icons.arrow_forward_rounded,
    onPressed: onReview,
    isFullWidth: true,
  );
}
