// The horizon (005d decision 5): a line along the strip's bottom edge from the session start to now.
// Flat by default; a soft amber rise spans each shift the engine saw, ticks for marks, dots for
// check-ins. It carries events only, never a score: there is nothing to maximise.

import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'strip_state.dart';
import 'theme.dart';

/// Where `t` falls in the session, 0 at its start and 1 now, kept on the line.
double xOf(double t, {required double started, required double now}) {
  final span = now - started;
  if (span <= 0) return 1.0;
  return ((t - started) / span).clamp(0.0, 1.0).toDouble();
}

class Horizon extends StatelessWidget {
  const Horizon({super.key, required this.started, required this.now, required this.moments});

  final double started;
  final double now;
  final List<Moment> moments;

  @override
  Widget build(BuildContext context) => CustomPaint(
        key: const Key('horizon'),
        painter: _HorizonPainter(started, now, moments),
        size: Size.infinite,
      );
}

class _HorizonPainter extends CustomPainter {
  _HorizonPainter(this.started, this.now, this.moments);

  final double started;
  final double now;
  final List<Moment> moments;

  static const _rise = 9.0; // how high a shift lifts the line
  static const _minWidth = 28.0; // a short shift still reads as a rise

  @override
  void paint(Canvas canvas, Size size) {
    final base = size.height - 2.5;
    double x(double t) => xOf(t, started: started, now: now) * size.width;

    canvas.drawLine(Offset(0, base), Offset(size.width, base), Paint()..color = hairline..strokeWidth = 1);

    for (final m in moments.where((m) => m.kind == MomentKind.shift)) {
      final open = m.end == null;
      var a = x(m.start);
      var b = x(m.end ?? now);
      if (b - a < _minWidth) {
        final mid = (a + b) / 2;
        a = math.max(0, mid - _minWidth / 2);
        b = math.min(size.width, mid + _minWidth / 2);
      }
      final w = b - a;
      final rise = Path()
        ..moveTo(a, base)
        ..cubicTo(a + w * 0.35, base, a + w * 0.3, base - _rise, a + w / 2, base - _rise)
        ..cubicTo(a + w * 0.7, base - _rise, a + w * 0.65, base, b, base);
      canvas.drawPath(
        rise,
        Paint()
          ..color = phosphorAmber.withValues(alpha: open ? 0.9 : 0.5)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..strokeCap = StrokeCap.round,
      );
    }

    final marks = Paint()
      ..color = inkSoft
      ..strokeWidth = 1.5
      ..strokeCap = StrokeCap.round;
    for (final m in moments) {
      final at = x(m.start);
      if (m.kind == MomentKind.mark) canvas.drawLine(Offset(at, base - 6), Offset(at, base + 1), marks);
      if (m.kind == MomentKind.checkin) canvas.drawCircle(Offset(at, base), 2.2, Paint()..color = inkSoft);
    }
  }

  @override
  bool shouldRepaint(_HorizonPainter old) => old.started != started || old.now != now || old.moments != moments;
}
