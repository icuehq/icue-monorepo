import 'dart:ui' show PathMetric;

import 'package:material_ui/material_ui.dart';

/// The green badge of a paid receipt: it pops in, two rings ripple out of it
/// and the tick draws itself. Plays once when shown.
class PaymentSuccessBadge extends StatefulWidget {
  const PaymentSuccessBadge({required this.size, super.key});

  final double size;

  @override
  State<PaymentSuccessBadge> createState() => _PaymentSuccessBadgeState();
}

class _PaymentSuccessBadgeState extends State<PaymentSuccessBadge>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_controller.isAnimating || _controller.isCompleted) return;
    // Users who turned animations off get the finished badge at once.
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.value = 1;
    } else {
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    image: true,
    child: RepaintBoundary(
      child: CustomPaint(
        size: Size.square(widget.size),
        painter: _BadgePainter(_controller),
      ),
    ),
  );
}

class _BadgePainter extends CustomPainter {
  _BadgePainter(this._progress) : super(repaint: _progress);

  final Animation<double> _progress;

  /// 0 to 1 while the animation is between [start] and [end] of its run.
  double _span(double start, double end, Curve curve) => curve.transform(
    ((_progress.value - start) / (end - start)).clamp(0.0, 1.0),
  );

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.width / 2;

    // Rings ripple out and fade, the second one a beat behind.
    for (final delay in const [0.15, 0.3]) {
      final t = _span(delay, delay + 0.55, Curves.easeOutCubic);
      if (t == 0 || t == 1) continue;
      canvas.drawCircle(
        center,
        radius * (1 + 0.8 * t),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = Colors.green.shade400.withValues(alpha: 0.4 * (1 - t)),
      );
    }

    final pop = _span(0, 0.35, Curves.easeOutBack);
    canvas
      ..save()
      ..translate(center.dx, center.dy)
      ..scale(pop)
      ..translate(-center.dx, -center.dy)
      ..drawCircle(center, radius - 1, Paint()..color = Colors.green.shade50)
      ..drawCircle(
        center,
        radius - 1,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = Colors.green.shade200,
      )
      ..restore();

    final tick = Path()
      ..moveTo(size.width * 0.29, size.height * 0.53)
      ..lineTo(size.width * 0.44, size.height * 0.67)
      ..lineTo(size.width * 0.72, size.height * 0.37);
    final drawn = _span(0.3, 0.7, Curves.easeInOutCubic);
    final partial = Path();
    for (final PathMetric metric in tick.computeMetrics()) {
      partial.addPath(
        metric.extractPath(0, metric.length * drawn),
        Offset.zero,
      );
    }
    canvas.drawPath(
      partial,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = size.width * 0.075
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = Colors.green.shade600,
    );
  }

  @override
  bool shouldRepaint(_BadgePainter oldDelegate) =>
      oldDelegate._progress != _progress;
}
