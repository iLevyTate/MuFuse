// A measure's last minutes as a line (044, 046): the chat's A2UI card and the Now card draw their
// rows with it, in place of a dot on a track that read as a slider.

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import 'monitor_paint.dart';
import 'theme.dart';

/// The colour of each line: Live's colour for a rhythm, plain ink for anything else.
const trendTones = {'alpha': alphaColour, 'theta': thetaColour, 'beta': betaColour, 'heart': inkBody};

/// A measure's last minutes (044): a line, older faint and the newest bright, over the usual range
/// as a soft band, ending on a dot for the value now. A gap (null) breaks the line. No track and
/// no handle: the old bar with a dot read as a slider to drag. With `floor` and `ceiling` the
/// scale is fixed and the line kept inside it (the Now card's ±3, 046); else it fits the points.
class TrendPainter extends CustomPainter {
  TrendPainter(this.points, this.low, this.high, this.tone, {this.floor, this.ceiling});
  final List<double?> points;
  final double? low, high;
  final Color tone;
  final double? floor, ceiling;

  @override
  void paint(Canvas canvas, Size size) {
    final known = [for (final p in points) ?p, ?low, ?high];
    if (known.isEmpty) return;
    var lo = known.reduce(math.min), hi = known.reduce(math.max);
    final pad = math.max((hi - lo) * .18, hi.abs() * .02 + 1e-9);
    lo -= pad;
    hi += pad;
    if (floor != null && ceiling != null) (lo, hi) = (floor!, ceiling!);
    const inset = 4.0; // room for the dot at either end
    double y(double v) => inset + (1 - ((v - lo) / (hi - lo)).clamp(0.0, 1.0)) * (size.height - 2 * inset);
    final step = points.length > 1 ? (size.width - 2 * inset) / (points.length - 1) : 0.0;
    double x(int i) => points.length > 1 ? inset + i * step : size.width - inset;
    if (low != null && high != null) {
      // the usual range: a faint wash between two hairlines, like a chart's reference lines
      final top = y(high!), bottom = y(low!);
      canvas.drawRect(Rect.fromLTRB(0, top, size.width, bottom), fill(paper(.035)));
      final edge = stroke(paper(.13), 1, round: false);
      canvas.drawLine(Offset(0, top), Offset(size.width, top), edge);
      canvas.drawLine(Offset(0, bottom), Offset(size.width, bottom), edge);
    }
    final line = stroke(tone, 1.7)
      ..shader = ui.Gradient.linear(Offset.zero, Offset(size.width, 0), [tone.withValues(alpha: .25), tone], [0, 1]);
    var run = <Offset>[];
    void flush() {
      if (run.length > 1) glowLine(canvas, smoothPath(run), line, glow: .35);
      run = [];
    }

    for (final (i, p) in points.indexed) {
      p == null ? flush() : run.add(Offset(x(i), y(p)));
    }
    flush();
    final last = points.isEmpty ? null : points.last;
    if (last != null) {
      final at = Offset(x(points.length - 1), y(last));
      canvas.drawCircle(at, 5.5, fill(tone.withValues(alpha: .18)));
      canvas.drawCircle(at, 3, fill(tone));
    }
  }

  @override
  bool shouldRepaint(TrendPainter old) =>
      !listEquals(old.points, points) ||
      old.low != low ||
      old.high != high ||
      old.tone != tone ||
      old.floor != floor ||
      old.ceiling != ceiling;
}
