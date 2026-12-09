// Drawing helpers for the monitor window's painters, ported from the approved mockups
// (specs/015-brain-monitor/mockups/): smooth lines, the hatch for "no reading", the glow, the fade
// along a live trace, drawn diamonds and ticks (Plex has neither ◆ nor ✓), and SVG-style text.

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import 'theme.dart';

/// Bench Paper at `a` opacity: the mockups' ink(a).
Color paper(double a) => paperBase.withValues(alpha: a);

/// An open curve through `pts` (the mockups' `smooth`: Catmull-Rom as cubic Béziers).
Path smoothPath(List<Offset> pts) {
  final path = Path();
  if (pts.isEmpty) return path;
  path.moveTo(pts[0].dx, pts[0].dy);
  for (var i = 0; i < pts.length - 1; i++) {
    final p0 = i > 0 ? pts[i - 1] : pts[i];
    final p1 = pts[i];
    final p2 = pts[i + 1];
    final p3 = i + 2 < pts.length ? pts[i + 2] : p2;
    path.cubicTo(
      p1.dx + (p2.dx - p0.dx) / 6,
      p1.dy + (p2.dy - p0.dy) / 6,
      p2.dx - (p3.dx - p1.dx) / 6,
      p2.dy - (p3.dy - p1.dy) / 6,
      p2.dx,
      p2.dy,
    );
  }
  return path;
}

/// A closed curve through `pts` (the mockups' `closedPath`).
Path closedSmoothPath(List<Offset> pts) {
  final path = Path();
  final n = pts.length;
  if (n == 0) return path;
  path.moveTo(pts[0].dx, pts[0].dy);
  for (var i = 0; i < n; i++) {
    final p0 = pts[(i - 1 + n) % n];
    final p1 = pts[i];
    final p2 = pts[(i + 1) % n];
    final p3 = pts[(i + 2) % n];
    path.cubicTo(
      p1.dx + (p2.dx - p0.dx) / 6,
      p1.dy + (p2.dy - p0.dy) / 6,
      p2.dx - (p3.dx - p1.dx) / 6,
      p2.dy - (p3.dy - p1.dy) / 6,
      p2.dx,
      p2.dy,
    );
  }
  return path..close();
}

/// Straight segments through `pts`: raw signal is drawn as it is, never smoothed.
Path linePath(List<Offset> pts) {
  final path = Path();
  for (final (i, p) in pts.indexed) {
    i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
  }
  return path;
}

Paint stroke(Color c, double width, {bool round = true}) => Paint()
  ..color = c
  ..style = PaintingStyle.stroke
  ..strokeWidth = width
  ..strokeCap = round ? StrokeCap.round : StrokeCap.butt
  ..strokeJoin = StrokeJoin.round;

Paint fill(Color c) => Paint()..color = c;

/// A line with a soft glow under it (the mockups' `filter: glow`).
void glowLine(Canvas canvas, Path path, Paint line, {double blur = 2.2, double glow = 0.55}) {
  final soft = Paint()
    ..color = line.color.withValues(alpha: line.color.a * glow)
    ..shader = line.shader
    ..style = PaintingStyle.stroke
    ..strokeWidth = line.strokeWidth + 1.5
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round
    ..maskFilter = MaskFilter.blur(BlurStyle.normal, blur);
  canvas.drawPath(path, soft);
  canvas.drawPath(path, line);
}

/// Paper that fades in from the left: older signal faint, the newest bright.
Shader fadeShader(Rect r, {double start = 0.1, double mid = 0.6}) => ui.Gradient.linear(
      r.centerLeft,
      r.centerRight,
      [paper(start), paper(mid), paper(1)],
      [0, 0.5, 1],
    );

/// Diagonal hatching over `r`: a stretch with no reading. Nothing is drawn over it.
void hatch(Canvas canvas, Rect r, {double radius = 4, double alpha = 0.22, double ground = 0.03}) {
  if (r.width <= 0 || r.height <= 0) return;
  final rr = RRect.fromRectAndRadius(r, Radius.circular(math.min(radius, math.min(r.width, r.height) / 2)));
  canvas.save();
  canvas.clipRRect(rr);
  canvas.drawRect(r, fill(paper(ground)));
  final p = stroke(paper(alpha), 1.2, round: false);
  const step = 6.0 * math.sqrt2; // the mockups' 6 px pattern, turned 45°
  for (var x = r.left - r.height; x < r.right + step; x += step) {
    canvas.drawLine(Offset(x, r.bottom), Offset(x + r.height, r.top), p);
  }
  canvas.restore();
}

/// A diamond centred on `c` with half-diagonal `a`.
Path diamondPath(Offset c, double a) => Path()
  ..moveTo(c.dx, c.dy - a)
  ..lineTo(c.dx + a, c.dy)
  ..lineTo(c.dx, c.dy + a)
  ..lineTo(c.dx - a, c.dy)
  ..close();

/// A tick drawn as two strokes, about `size` wide, its foot near `c`.
void drawTick(Canvas canvas, Offset c, Color colour, {double size = 9, double width = 1.6}) {
  final s = size / 9;
  final path = Path()
    ..moveTo(c.dx - 4 * s, c.dy - 1 * s)
    ..lineTo(c.dx - 1 * s, c.dy + 2 * s)
    ..lineTo(c.dx + 5 * s, c.dy - 5 * s);
  canvas.drawPath(path, stroke(colour, width));
}

/// A dashed circle (Flutter has no dash pattern for strokes).
void dashedCircle(Canvas canvas, Offset c, double r, Paint p, {double dash = 2.5, double gap = 2.5}) {
  final around = 2 * math.pi * r;
  final n = math.max(4, (around / (dash + gap)).floor());
  final sweep = 2 * math.pi / n * dash / (dash + gap);
  final rect = Rect.fromCircle(center: c, radius: r);
  for (var i = 0; i < n; i++) {
    canvas.drawArc(rect, 2 * math.pi * i / n, sweep, false, p);
  }
}

/// The size of four signal bars `height` tall (036).
Size signalBarsSize(double height) => Size(height * 1.3, height);

/// A phone's signal bars (036): four bars rising left to right in a box `signalBarsSize(height)`
/// whose top-left is `at`; the first `bars` filled in `colour`, the rest outlined (in `colour`
/// when none is filled: red for not touching, faint for nothing yet). They grade the signal only.
void drawSignalBars(Canvas canvas, Offset at, int bars, Color colour, {double height = 12}) {
  final size = signalBarsSize(height);
  final gap = size.width * .1;
  final w = (size.width - 3 * gap) / 4;
  for (var i = 0; i < 4; i++) {
    final h = height * (.4 + .2 * i);
    final r = Rect.fromLTWH(at.dx + i * (w + gap), at.dy + height - h, w, h);
    final rr = RRect.fromRectAndRadius(r, Radius.circular(w * .3));
    final (filled, c) = signalBarLook(i, bars, colour);
    canvas.drawRRect(filled ? rr : rr.deflate(.5), filled ? fill(c) : stroke(c, 1, round: false));
  }
}

/// Bar `i` of four when `bars` are lit: filled in the status colour, or an empty outline that is
/// always a faint grey (041: red outlines at 0 bars read as four full red bars).
(bool, Color) signalBarLook(int i, int bars, Color colour) => i < bars ? (true, colour) : (false, paper(.28));

/// A dashed straight line.
void dashedLine(Canvas canvas, Offset a, Offset b, Paint p, {double dash = 2, double gap = 3}) {
  final d = b - a;
  final length = d.distance;
  if (length == 0) return;
  final u = d / length;
  for (var s = 0.0; s < length; s += dash + gap) {
    canvas.drawLine(a + u * s, a + u * math.min(s + dash, length), p);
  }
}

enum Anchor { start, middle, end }

/// Text placed as SVG places it: `at` is the baseline point, `anchor` the side it hangs from.
/// Returns the width drawn.
/// Past `maxWidth` the text ends in an ellipsis.
double drawText(Canvas canvas, String text, Offset at, TextStyle style, {Anchor anchor = Anchor.start, double? maxWidth}) {
  final tp = TextPainter(text: TextSpan(text: text, style: style), textDirection: TextDirection.ltr, maxLines: 1, ellipsis: '…')
    ..layout(maxWidth: maxWidth ?? double.infinity);
  final baseline = tp.computeDistanceToActualBaseline(TextBaseline.alphabetic);
  final dx = switch (anchor) {
    Anchor.start => 0.0,
    Anchor.middle => -tp.width / 2,
    Anchor.end => -tp.width,
  };
  tp.paint(canvas, Offset(at.dx + dx, at.dy - baseline));
  return tp.width;
}

/// `text` in lines of at most `maxWidth`, broken between words, at most `lines` of them (the last
/// one takes what is left).
List<String> wrapText(String text, TextStyle style, double maxWidth, {int lines = 2}) {
  final out = <String>[];
  var cur = '';
  for (final word in text.split(' ')) {
    final next = cur.isEmpty ? word : '$cur $word';
    if (cur.isNotEmpty && out.length < lines - 1 && textWidth(next, style) > maxWidth) {
      out.add(cur);
      cur = word;
    } else {
      cur = next;
    }
  }
  if (cur.isNotEmpty) out.add(cur);
  return out;
}

double textWidth(String text, TextStyle style) =>
    (TextPainter(text: TextSpan(text: text, style: style), textDirection: TextDirection.ltr)..layout()).width;

/// Small mono text on charts ("−2:00", "AF7"); never under 10.5 px (ux pass G3).
TextStyle chartMono(double size, [Color colour = caption]) {
  assert(size >= 10.5, 'mono captions are at least 10.5 px');
  return TextStyle(fontFamily: mono, fontSize: size, color: colour, height: 1);
}

/// Small sans text on charts ("your usual alpha"); never under 11 px (ux pass G3).
TextStyle chartSans(double size, [Color colour = inkSoft, FontWeight weight = FontWeight.w400]) {
  assert(size >= 11, 'sans captions are at least 11 px');
  return TextStyle(fontFamily: sans, fontSize: size, color: colour, fontWeight: weight, height: 1);
}

/// Runs of indices where `keep` holds, so a line can be broken where there was no reading.
List<List<int>> runs(int n, bool Function(int i) keep) {
  final out = <List<int>>[];
  var cur = <int>[];
  for (var i = 0; i < n; i++) {
    if (keep(i)) {
      cur.add(i);
    } else if (cur.isNotEmpty) {
      out.add(cur);
      cur = <int>[];
    }
  }
  if (cur.isNotEmpty) out.add(cur);
  return out;
}

/// `HH:MM` on this machine's clock for engine time `t` (seconds since 1970).
String clockOf(double t) {
  final d = DateTime.fromMillisecondsSinceEpoch((t * 1000).round());
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(d.hour)}:${two(d.minute)}';
}
