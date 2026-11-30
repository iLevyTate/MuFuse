// The head seen from above (015 decision 15), ported from the mockups' `topHead()` (parts.js):
// the head outline, ears and nose, the band, the brain's two halves with their main grooves, the
// light source and its four detectors, and the four EEG sensors at their places. It is never
// coloured by activity (four sensors cannot make a map): each sensor carries a shape, a word and a
// colour that grades its signal. An ear sensor wears a dashed ring in the seconds it does not
// read clean, and is drawn solid when the engine counts it (018).

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'monitor_paint.dart';
import 'monitor_state.dart';
import 'theme.dart';

/// The colour of a sensor's contact. It grades the signal only.
Color contactColour(String? contact) => switch (contact) {
      'good' => scopeGreen,
      'settling' || 'noisy' => fairAmber,
      'none' => clipRed,
      _ => inkFaint,
    };

/// The word for a forehead sensor's contact.
String contactWord(String? contact) => switch (contact) {
      'good' => 'reading',
      'settling' => 'settling',
      'noisy' => 'noisy',
      'none' => 'no reading',
      _ => 'waiting',
    };

/// The word for any sensor on Live. An ear sensor says "reading" in the seconds it is counted, and
/// "not clean yet" while it touches but is not (018).
String sensorWord(String sensor, String? contact, [bool counted = false]) {
  if (isForehead(sensor)) return contactWord(contact);
  if (counted) return 'reading';
  return switch (contact) {
    'good' => 'not clean yet',
    'settling' || 'noisy' => 'dropping out',
    'none' => 'not touching',
    _ => 'waiting',
  };
}

/// The colour of a sensor as drawn: its contact, except that an ear sensor counted this second is
/// clean, and one touching but not counted is not clean yet. It grades the signal only.
Color sensorColour(String sensor, String? contact, [bool counted = false]) {
  if (isForehead(sensor)) return contactColour(contact);
  if (counted) return scopeGreen;
  return contact == 'good' ? fairAmber : contactColour(contact);
}

/// One sensor as drawn: where it sits (degrees from the nose), its colour, word and ring.
class SensorMark {
  const SensorMark(this.name, this.theta, this.colour, this.word, {required this.dashed});

  /// The four EEG sensors as drawn for `contact` (sensor → contact state); `counts` says which
  /// sensors count now (the forehead always, an ear only in the seconds it reads clean).
  static List<SensorMark> all(
    String? Function(String sensor) contact, {
    bool Function(String sensor) counts = isForehead,
    String Function(String sensor, String? contact, bool counted)? word,
  }) =>
      [
        for (final (name, theta) in const [('AF7', -42.0), ('AF8', 42.0), ('TP9', -112.0), ('TP10', 112.0)])
          SensorMark(
            name,
            theta,
            sensorColour(name, contact(name), counts(name)),
            (word ?? sensorWord)(name, contact(name), counts(name)),
            dashed: !counts(name), // an ear sensor in the seconds it does not read clean
          ),
      ];

  final String name;
  final double theta;
  final Color colour;
  final String word;
  final bool dashed;
}

/// Labels beside each sensor (Live) or on leader lines to the sides (Fit).
enum HeadLabels { beside, leaders }

class HeadPainter extends CustomPainter {
  HeadPainter({
    required this.sensors,
    this.labels = HeadLabels.beside,
    this.lit = false,
    this.note = '',
  });

  final List<SensorMark> sensors;
  final HeadLabels labels;
  final bool lit; // the pulse is visible: the light detectors show green
  final String note; // under the head; "◆" and "▢" in it are drawn as shapes

  bool get _beside => labels == HeadLabels.beside;

  // The mockups' boxes: overview2.html (434 x 366) and fit.html (664 x 330). The height sets the
  // scale; a narrower box keeps the text size and brings Fit's labels closer to the head.
  double get _height => _beside ? 366 : 330;
  double get _narrowest => _beside ? 434 : 560;
  double get _cy => _beside ? 186 : 166;
  Size get _radii => _beside ? const Size(124, 150) : const Size(116, 140);

  @override
  void paint(Canvas canvas, Size size) {
    final s = math.min(1.3, math.min(size.height / _height, size.width / _narrowest));
    canvas.save();
    canvas.translate(0, (size.height - _height * s) / 2);
    canvas.scale(s);
    _draw(canvas, size.width / s);
    canvas.restore();
  }

  void _draw(Canvas canvas, double width) {
    final cx = width / 2, cy = _cy, rx = _radii.width, ry = _radii.height;
    final leader = math.min(176.0, width / 2 - 145);
    Offset at(double th, double k) {
      final t = th * math.pi / 180;
      return Offset(cx + rx * k * math.sin(t), cy - ry * k * math.cos(t));
    }

    final k = math.min(rx / 170, ry / 206);
    final outline = stroke(paper(.3), 1.2);

    // ears and nose
    for (final side in const [-1.0, 1.0]) {
      final e = at(side * 97, 1);
      canvas.drawPath(
        Path()
          ..moveTo(e.dx, e.dy - ry * .14)
          ..cubicTo(e.dx + side * rx * .12, e.dy - ry * .16, e.dx + side * rx * .12, e.dy + ry * .12, e.dx, e.dy + ry * .14),
        outline,
      );
    }
    canvas.drawPath(
      Path()
        ..moveTo(cx - rx * .09, cy - ry + 2)
        ..quadraticBezierTo(cx, cy - ry * 1.14, cx + rx * .09, cy - ry + 2),
      outline,
    );
    // the head and the band
    final head = Rect.fromCenter(center: Offset(cx, cy), width: rx * 2, height: ry * 2);
    canvas.drawOval(head, fill(paper(.02)));
    canvas.drawOval(head, outline);
    canvas.drawOval(
      Rect.fromCenter(center: Offset(cx, cy), width: rx * 1.95, height: ry * 1.95),
      stroke(paper(.06), 11, round: false),
    );

    // the brain: two halves, then the main grooves an atlas would draw
    Offset q(double x, double y, double side) => Offset(cx - side * x * k, cy + y * k);
    for (final side in const [-1.0, 1.0]) {
      final half = closedSmoothPath([for (final (x, y) in _outline) q(x, y, side)]);
      canvas.drawPath(half, fill(paper(.035)));
      canvas.drawPath(half, stroke(paper(.55), 1.4));
      for (final groove in _grooves) {
        canvas.drawPath(smoothPath([for (final (x, y) in groove) q(x, y, side)]), stroke(paper(.26), 1.2));
      }
    }
    final lobe = TextStyle(fontFamily: mono, fontSize: 10.5, letterSpacing: 1.6, color: paper(.35), height: 1);
    for (final (x, y, t) in const [(50.0, -92.0, 'FRONT'), (50.0, 40.0, 'TOP'), (32.0, 112.0, 'BACK')]) {
      drawText(canvas, t, Offset(cx + x * k / .78, cy + y * k / .78), lobe, anchor: Anchor.middle);
    }

    // roughly what each sensor hears (Live only)
    if (_beside) {
      for (final m in sensors) {
        final c = at(m.theta, .8);
        final r = rx * .27;
        final reach = Paint()
          ..shader = ui.Gradient.radial(c, r, [paper(m.dashed ? .07 : .1), paper(0)]);
        canvas.drawCircle(c, r, reach);
        dashedCircle(canvas, c, r, stroke(paper(.22), 1, round: false), dash: 2, gap: 4);
      }
    }

    // the light source and its four detectors
    canvas.drawPath(diamondPath(at(0, .975), 5), fill(ink));
    for (final th in const [-19.0, -6.5, 6.5, 19.0]) {
      final c = at(th, .975);
      final r = RRect.fromRectAndRadius(Rect.fromCenter(center: c, width: 7, height: 7), const Radius.circular(1.5));
      canvas.drawRRect(r, fill(canvasDeep));
      canvas.drawRRect(r, stroke(lit ? scopeGreen : inkSoft, 1.2));
    }

    // the EEG sensors, with their words
    for (final m in sensors) {
      final c = at(m.theta, .975);
      final side = m.theta.sign;
      canvas.drawCircle(
        c,
        12.35,
        Paint()
          ..color = m.colour.withValues(alpha: .3)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
      );
      if (m.dashed) dashedCircle(canvas, c, 10.5, stroke(inkSoft, 1.2, round: false));
      canvas.drawCircle(c, 6.5, fill(m.colour));
      final wordColour = m.colour;
      if (_beside) {
        final a = side < 0 ? Anchor.end : Anchor.start;
        final tx = c.dx + side * 20;
        drawText(canvas, m.name, Offset(tx, c.dy - 2), chartSans(11.5, ink, FontWeight.w500), anchor: a);
        drawText(canvas, m.word, Offset(tx, c.dy + 13), chartSans(11, wordColour), anchor: a);
      } else {
        final lx = cx + side * leader;
        canvas.drawLine(Offset(c.dx + side * 14, c.dy), Offset(lx - side * 8, c.dy), stroke(paper(.22), 1, round: false));
        final a = side < 0 ? Anchor.end : Anchor.start;
        drawText(canvas, m.name, Offset(lx, c.dy - 3), chartSans(12.5, ink, FontWeight.w500), anchor: a);
        drawText(canvas, m.word, Offset(lx, c.dy + 13), chartSans(11, wordColour), anchor: a);
      }
    }

    if (note.isNotEmpty) _note(canvas, Offset(cx, _beside ? cy + ry + 24 : 328));
  }

  /// The caption, centred, with "◆" and "▢" drawn as the shapes they stand for.
  void _note(Canvas canvas, Offset at) {
    final style = chartSans(11, caption);
    final parts = note.split(RegExp('(?=[◆▢])|(?<=[◆▢])'));
    double w(String p) => p == '◆' || p == '▢' ? 9 : textWidth(p, style);
    var x = at.dx - parts.fold<double>(0, (a, p) => a + w(p)) / 2;
    for (final p in parts) {
      if (p == '◆') {
        canvas.drawPath(diamondPath(Offset(x + 4.5, at.dy - 3.5), 3.5), fill(caption));
      } else if (p == '▢') {
        canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(x + 4.5, at.dy - 3.5), width: 7, height: 7), const Radius.circular(1.5)),
          stroke(caption, 1),
        );
      } else {
        drawText(canvas, p, Offset(x, at.dy), style);
      }
      x += w(p);
    }
  }

  static const _outline = [
    (-5.0, -182.0), (-30.0, -186.0), (-62.0, -176.0), (-92.0, -154.0), (-116.0, -122.0), (-132.0, -84.0),
    (-142.0, -40.0), (-147.0, 6.0), (-146.0, 52.0), (-138.0, 96.0), (-122.0, 134.0), (-98.0, 160.0),
    (-66.0, 176.0), (-34.0, 182.0), (-6.0, 178.0), (-4.0, 120.0), (-6.0, 60.0), (-3.0, 0.0), (-5.0, -60.0),
    (-3.0, -120.0),
  ];

  static const _grooves = [
    [(-4.0, -4.0), (-40.0, -12.0), (-78.0, -26.0), (-110.0, -44.0), (-136.0, -60.0)], // central
    [(-22.0, -40.0), (-60.0, -50.0), (-98.0, -66.0), (-124.0, -86.0)], // precentral
    [(-24.0, 22.0), (-62.0, 10.0), (-102.0, -8.0), (-136.0, -20.0)], // postcentral
    [(-38.0, -50.0), (-42.0, -96.0), (-36.0, -140.0), (-26.0, -168.0)], // superior frontal
    [(-92.0, -70.0), (-98.0, -110.0), (-84.0, -146.0), (-62.0, -166.0)], // inferior frontal
    [(-66.0, 14.0), (-74.0, 58.0), (-68.0, 104.0), (-50.0, 146.0)], // intraparietal
    [(-4.0, 128.0), (-26.0, 134.0), (-44.0, 128.0)], // parieto-occipital
  ];

  @override
  bool shouldRepaint(HeadPainter old) => true;
}
