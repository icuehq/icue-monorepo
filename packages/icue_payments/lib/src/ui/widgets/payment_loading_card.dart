import 'dart:math' as math;

import 'package:icue_ui/icue_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:parent_l10n/parent_l10n.dart';

/// What the payment is waiting for while the loading view is up.
enum PaymentLoadingPhase {
  /// Opening the gateway.
  connecting,

  /// Asking the server whether the money arrived.
  verifying,
}

/// Gateway loading / verification view: a lock badge under a sweeping arc, the
/// amount being paid, the three stages of the payment and, when the gateway is
/// slow, a way to check the status by hand.
class PaymentLoadingCard extends StatefulWidget {
  const PaymentLoadingCard({
    required this.phase,
    this.amount,
    this.onCheckStatus,
    super.key,
  });

  final PaymentLoadingPhase phase;

  /// What is being paid, shown above the stages when known.
  final num? amount;

  /// Null hides the "check payment status" link.
  final VoidCallback? onCheckStatus;

  @override
  State<PaymentLoadingCard> createState() => _PaymentLoadingCardState();
}

class _PaymentLoadingCardState extends State<PaymentLoadingCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _spin = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Users who turned animations off get a still badge.
    if (MediaQuery.disableAnimationsOf(context)) {
      _spin.stop();
    } else if (!_spin.isAnimating) {
      _spin.repeat();
    }
  }

  @override
  void dispose() {
    _spin.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = ParentLocalizations.of(context);
    final theme = Theme.of(context);
    final textTheme = theme.textTheme;
    final primary = theme.colorScheme.primary;
    final isCompact = MediaQuery.sizeOf(context).width < 360;
    final verifying = widget.phase == PaymentLoadingPhase.verifying;
    final badge = isCompact ? 84.0 : 96.0;

    return Center(
      child: SingleChildScrollView(
        padding: EdgeInsets.symmetric(
          horizontal: isCompact ? 16 : 24,
          vertical: 24,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox.square(
              dimension: badge + 40,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  RepaintBoundary(
                    child: CustomPaint(
                      size: Size.square(badge + 40),
                      painter: _GatewayPainter(_spin, primary),
                    ),
                  ),
                  Container(
                    width: badge,
                    height: badge,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          primary.withValues(alpha: 0.14),
                          primary.withValues(alpha: 0.05),
                        ],
                      ),
                    ),
                    child: Icon(
                      Icons.lock_rounded,
                      size: badge * 0.42,
                      color: primary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              child: Text(
                verifying ? l10n.verifyingPayment : l10n.connectingToGateway,
                key: ValueKey(widget.phase),
                textAlign: TextAlign.center,
                style:
                    (isCompact ? textTheme.titleSmall : textTheme.titleMedium)
                        ?.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
            if (widget.amount != null) ...[
              const SizedBox(height: 14),
              Text(
                l10n.amountToPay,
                style: textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                  letterSpacing: 0.6,
                ),
              ),
              Text(
                widget.amount!.toRupees(),
                style: textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: primary,
                ),
              ),
            ],
            const SizedBox(height: 24),
            _StageList(
              labels: [
                l10n.paymentStepOrder,
                l10n.paymentStepGateway,
                l10n.paymentStepConfirm,
              ],
              activeIndex: verifying ? 2 : 1,
            ),
            const SizedBox(height: 24),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.amber.shade50,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.amber.shade300),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.info_outline_rounded,
                    size: 16,
                    color: Colors.amber.shade900,
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      l10n.dontCloseApp,
                      style: TextStyle(
                        fontSize: isCompact ? 11 : 12,
                        fontWeight: FontWeight.w600,
                        color: Colors.amber.shade900,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            AnimatedSize(
              duration: const Duration(milliseconds: 250),
              curve: Curves.easeOutCubic,
              child: widget.onCheckStatus == null
                  ? const SizedBox(width: double.infinity)
                  : Padding(
                      padding: const EdgeInsets.only(top: 16),
                      child: Column(
                        children: [
                          Text(
                            l10n.takingLonger,
                            style: textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                          TextButton(
                            onPressed: widget.onCheckStatus,
                            child: Text(l10n.checkPaymentStatus),
                          ),
                        ],
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A sweeping arc and two soft pulses around the badge.
class _GatewayPainter extends CustomPainter {
  _GatewayPainter(this._spin, this._color) : super(repaint: _spin);

  final Animation<double> _spin;
  final Color _color;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final outer = size.width / 2 - 3;
    final turn = _spin.value * 2 * math.pi;

    for (final offset in const [0.0, 0.5]) {
      final t = (_spin.value + offset) % 1;
      canvas.drawCircle(
        center,
        outer * (0.78 + 0.22 * Curves.easeOut.transform(t)),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = _color.withValues(alpha: 0.18 * (1 - t)),
      );
    }

    final rect = Rect.fromCircle(center: center, radius: outer);
    canvas
      ..drawCircle(
        center,
        outer,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..color = _color.withValues(alpha: 0.08),
      )
      ..save()
      ..translate(center.dx, center.dy)
      ..rotate(turn)
      ..translate(-center.dx, -center.dy)
      ..drawArc(
        rect,
        0,
        math.pi * 1.1,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.5
          ..strokeCap = StrokeCap.round
          ..shader = SweepGradient(
            colors: [_color.withValues(alpha: 0), _color],
            stops: const [0, 1],
            endAngle: math.pi * 1.1,
          ).createShader(rect),
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_GatewayPainter oldDelegate) =>
      oldDelegate._color != _color;
}

/// The stages of a payment with the finished ones ticked.
class _StageList extends StatelessWidget {
  const _StageList({required this.labels, required this.activeIndex});

  final List<String> labels;
  final int activeIndex;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < labels.length; i++)
          IntrinsicHeight(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  width: 24,
                  child: Column(
                    children: [
                      _StageDot(
                        done: i < activeIndex,
                        active: i == activeIndex,
                      ),
                      if (i < labels.length - 1)
                        Expanded(
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 300),
                            width: 2,
                            margin: const EdgeInsets.symmetric(vertical: 2),
                            color: i < activeIndex
                                ? primary
                                : theme.colorScheme.outlineVariant,
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Padding(
                  padding: EdgeInsets.only(
                    bottom: i < labels.length - 1 ? 14 : 0,
                  ),
                  child: AnimatedDefaultTextStyle(
                    duration: const Duration(milliseconds: 300),
                    style: (theme.textTheme.bodyMedium ?? const TextStyle())
                        .copyWith(
                          fontWeight: i == activeIndex
                              ? FontWeight.w700
                              : FontWeight.w500,
                          color: i > activeIndex
                              ? theme.colorScheme.onSurfaceVariant
                              : theme.colorScheme.onSurface,
                        ),
                    child: Text(labels[i]),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _StageDot extends StatelessWidget {
  const _StageDot({required this.done, required this.active});

  final bool done;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOutCubic,
      width: 22,
      height: 22,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: done ? primary : Colors.transparent,
        border: Border.all(
          color: done || active ? primary : theme.colorScheme.outlineVariant,
          width: 2,
        ),
      ),
      child: done
          ? Icon(
              Icons.check_rounded,
              size: 14,
              color: theme.colorScheme.onPrimary,
            )
          : active
          ? Padding(
              padding: const EdgeInsets.all(4),
              child: CircularProgressIndicator(strokeWidth: 2, color: primary),
            )
          : null,
    );
  }
}
