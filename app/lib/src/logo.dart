// The MuFuse mark (docs/BRAND.md, concept 7J-3), drawn from assets/mufuse-icon.svg's paths so it
// stays sharp at any size: an amber impulse that hands off to a paper μ and a flat baseline.

import 'package:flutter/material.dart';

import 'theme.dart';

class MuLogo extends StatelessWidget {
  const MuLogo({super.key, this.size = 30});

  final double size;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(key: const Key('logo'), size: Size.square(size), painter: const _MuPainter());
}

class _MuPainter extends CustomPainter {
  const _MuPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 64, size.height / 64); // the SVG's 64-unit box
    Paint stroke(Color c, double w) => Paint()
      ..color = c
      ..style = PaintingStyle.stroke
      ..strokeWidth = w
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final impulse = Path()
      ..moveTo(3, 36)
      ..lineTo(11, 36)
      ..lineTo(14.5, 30)
      ..lineTo(18, 36)
      ..lineTo(23, 8)
      ..lineTo(30, 56)
      ..lineTo(34, 32)
      ..lineTo(36.5, 36)
      ..lineTo(40, 36);
    final baseline = Path()
      ..moveTo(52, 30)
      ..lineTo(52, 32)
      ..quadraticBezierTo(52, 36, 56, 36)
      ..lineTo(62, 36);
    final mu = Path()
      ..moveTo(42, 24)
      ..lineTo(42, 50)
      ..moveTo(42, 29)
      ..cubicTo(42, 33.5, 44.5, 36, 47, 36)
      ..cubicTo(49.5, 36, 52, 33.5, 52, 29)
      ..moveTo(52, 24)
      ..lineTo(52, 32);

    canvas.drawPath(impulse, stroke(phosphorAmber, 4.5));
    canvas.drawPath(baseline, stroke(benchPaper, 4.5));
    canvas.drawPath(mu, stroke(benchPaper, 6));
  }

  @override
  bool shouldRepaint(_MuPainter oldDelegate) => false;
}
