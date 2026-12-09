// The monitor window's charts, ported from the mockups: raw traces with the per-second quality
// strip, the two-minute rhythm lines, sparklines inside the usual range, the pulse, and the session
// timelines of Live and Look back. A stretch with no reading is a hatched gap; nothing is drawn
// over it and nothing is filled in (015 decision 16).

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'live_clock.dart';
import 'measures.dart';
import 'monitor_paint.dart';
import 'monitor_state.dart';
import 'theme.dart';

const _gapStep = 0.1; // raw samples further apart than this (s) are a gap in the signal

/// The values of `channel` in the `span` seconds of `trace` up to `end` (its newest sample when
/// not given), as (time, value), NaN kept.
List<(double, double)> window(Trace trace, String channel, double span, {double? end}) {
  final v = trace.v[channel];
  if (v == null || trace.isEmpty) return const [];
  final e = end ?? trace.t.last;
  return [
    for (var i = 0; i < trace.t.length; i++)
      if (trace.t[i] > e - span && trace.t[i] <= e) (trace.t[i], v[i]),
  ];
}

/// `runs` up to the shown `end` (025): later points left out, and a run that goes on past it
/// ending at `end` on its way to its next point, so a line grows into each new second.
List<List<(double, double)>> upTo(List<List<(double, double)>> runs, double end) {
  final out = <List<(double, double)>>[];
  for (final run in runs) {
    final kept = [for (final p in run) if (p.$1 <= end + 1e-9) p];
    if (kept.isEmpty) continue;
    if (kept.length < run.length) {
      final (t0, v0) = kept.last;
      final (t1, v1) = run[kept.length];
      final u = (end - t0) / (t1 - t0);
      if (u > 1e-6) kept.add((end, v0 + (v1 - v0) * u));
    }
    out.add(kept);
  }
  return out;
}

double _spread(Iterable<double> xs) {
  final m = _mean(xs);
  var n = 0, sq = 0.0;
  for (final x in xs) {
    if (x.isFinite) {
      sq += (x - m) * (x - m);
      n++;
    }
  }
  return n == 0 ? 0 : math.sqrt(sq / n);
}

/// Runs of finite samples without a time jump.
List<List<(double, double)>> pieces(List<(double, double)> xs, {double step = _gapStep}) {
  final out = <List<(double, double)>>[];
  var cur = <(double, double)>[];
  for (final (i, x) in xs.indexed) {
    final jump = i > 0 && x.$1 - xs[i - 1].$1 > step;
    if (!x.$2.isFinite || jump) {
      if (cur.length > 1) out.add(cur);
      cur = <(double, double)>[];
    }
    if (x.$2.isFinite) cur.add(x);
  }
  if (cur.length > 1) out.add(cur);
  return out;
}

double _mean(Iterable<double> xs) {
  var n = 0, sum = 0.0;
  for (final x in xs) {
    if (x.isFinite) {
      sum += x;
      n++;
    }
  }
  return n == 0 ? 0 : sum / n;
}

/// One second's place on the quality strip: [a, b) and how good it was (null: not judged yet).
typedef QualitySpan = (double a, double b, SecondQuality? q);

/// The per-second quality over the last `span` seconds ending at `end`.
List<QualitySpan> qualitySpans(List<Second> seconds, double end, double span) {
  final judged = seconds.isEmpty ? double.negativeInfinity : seconds.last.t;
  final out = <QualitySpan>[];
  for (var b = end.floorToDouble() + 1; b > end - span; b -= 1) {
    Second? found;
    for (final s in seconds) {
      if ((s.t - b).abs() < .5) found = s;
    }
    final q = found?.quality ?? (b <= judged + .5 ? SecondQuality.none : null);
    out.add((math.max(b - 1, end - span), math.min(b, end), q));
  }
  return out.reversed.toList();
}

/// Raw signal, one row per channel, the newest on the right; optionally the quality strip above.
class TracePainter extends CustomPainter {
  TracePainter({
    required this.trace,
    required this.channels,
    required this.span,
    this.seconds = const [],
    this.strip = false,
    this.microvolts = 60,
    this.clock,
  }) : super(repaint: clock);

  final Trace trace;
  final List<String> channels;
  final double span;
  final List<Second> seconds;
  final bool strip; // the per-second quality strip and hatched no-reading seconds
  final double microvolts; // half a row's height at most: a quiet signal is drawn larger (025)
  final LiveClock? clock;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final top = strip ? 26.0 : 4.0;
    final rowH = (size.height - top) / channels.length;
    if (trace.isEmpty) {
      drawText(canvas, 'no signal yet', Offset(w / 2, top + (size.height - top) / 2), chartSans(11, caption), anchor: Anchor.middle);
      return;
    }
    final end = clock?.raw.endFor(trace.t.last) ?? trace.t.last;
    double x(double t) => (t - (end - span)) / span * w;

    final spans = strip ? qualitySpans(seconds, end, span) : const <QualitySpan>[];
    if (strip) {
      for (final (a, b, q) in spans) {
        final r = Rect.fromLTRB(x(a) + 1, 0, x(b) - 1, 6);
        if (r.width <= 0) continue;
        switch (q) {
          case SecondQuality.reading:
            canvas.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(3)), fill(scopeGreen.withValues(alpha: .55)));
          case SecondQuality.partial:
            canvas.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(3)), fill(fairAmber.withValues(alpha: .5)));
          case SecondQuality.none:
            hatch(canvas, r, radius: 3);
          case null:
            canvas.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(3)), fill(paper(.08)));
        }
      }
      for (final (a, b, q) in spans) {
        if (q != SecondQuality.none) continue;
        final r = Rect.fromLTRB(x(a), top, x(b), size.height);
        hatch(canvas, r, radius: 0, alpha: .13, ground: .02);
        if (r.width >= 60) drawText(canvas, 'no reading', Offset(r.center.dx, 20), chartMono(10.5, inkSoft), anchor: Anchor.middle);
      }
    }
    bool blank(double t) => spans.any((s) => s.$3 == SecondQuality.none && t >= s.$1 && t < s.$2);

    for (final (row, name) in channels.indexed) {
      final y0 = top + rowH * (row + .62);
      final all = window(trace, name, span, end: end);
      final centre = _mean(all.map((e) => e.$2));
      final k = rowH * .45 / (3 * _spread(all.map((e) => e.$2))).clamp(math.min(15.0, microvolts), microvolts);
      final shown = [for (final e in all) blank(e.$1) ? (e.$1, double.nan) : e];
      final shader = fadeShader(Rect.fromLTWH(0, 0, w, size.height), start: .08);
      for (final piece in pieces(shown)) {
        final pts = [
          for (final (t, v) in piece) Offset(x(t), (y0 - (v - centre) * k).clamp(top + rowH * row, top + rowH * (row + 1))),
        ];
        glowLine(canvas, linePath(pts), stroke(paperBase, 1.15)..shader = shader, blur: 2);
      }
      drawText(canvas, name, Offset(0, y0 - rowH * .42), chartMono(10.5));
      if (all.isNotEmpty && all.last.$2.isFinite && !blank(all.last.$1)) {
        final yEnd = (y0 - (all.last.$2 - centre) * k).clamp(top + rowH * row, top + rowH * (row + 1));
        canvas.drawCircle(Offset(w, yEnd), 3, Paint()..color = ink..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1));
      }
    }
  }

  @override
  bool shouldRepaint(TracePainter old) => true;
}

/// A short trace in a sensor row: µV centred on its mean, or (the pulse) scaled to its own range.
class MiniTracePainter extends CustomPainter {
  MiniTracePainter(this.trace, this.channel, {this.span = 2, this.normalise = false, this.invert = false, this.dim = false, this.width = 1, this.clock})
      : super(repaint: clock);

  final Trace trace;
  final String channel;
  final double span;
  final bool normalise;
  final bool invert;
  final bool dim;
  final double width;
  final LiveClock? clock;

  @override
  void paint(Canvas canvas, Size size) {
    final end = trace.isEmpty ? 0.0 : (clock?.raw.endFor(trace.t.last) ?? trace.t.last);
    final xs = window(trace, channel, span, end: end);
    if (xs.isEmpty) {
      canvas.drawLine(Offset(0, size.height / 2), Offset(size.width, size.height / 2), stroke(paper(.08), 1));
      return;
    }
    double x(double t) => (t - (end - span)) / span * size.width;
    final finite = [for (final e in xs) if (e.$2.isFinite) e.$2];
    final lo = finite.isEmpty ? 0.0 : finite.reduce(math.min);
    final hi = finite.isEmpty ? 1.0 : finite.reduce(math.max);
    final centre = _mean(finite);
    final half = (3 * _spread(finite)).clamp(12.0, 65.0); // µV at the row's edge: a quiet signal larger (025)
    double y(double v) {
      if (normalise) {
        final u = hi > lo ? (v - lo) / (hi - lo) : .5;
        return size.height * .15 + (invert ? u : 1 - u) * size.height * .7;
      }
      return (size.height / 2 - (v - centre) * size.height * .45 / half).clamp(0, size.height);
    }

    final shader = fadeShader(Offset.zero & size);
    for (final piece in pieces(xs, step: normalise ? .2 : _gapStep)) {
      final p = stroke(paperBase.withValues(alpha: dim ? .6 : 1), width)..shader = shader;
      canvas.drawPath(linePath([for (final (t, v) in piece) Offset(x(t), y(v))]), p);
    }
    // a gap inside the window: hatched, nothing drawn over it
    for (var i = 1; i < xs.length; i++) {
      if (xs[i].$1 - xs[i - 1].$1 > (normalise ? .2 : _gapStep) * 2) {
        hatch(canvas, Rect.fromLTRB(x(xs[i - 1].$1), 1, x(xs[i].$1), size.height - 1));
      }
    }
  }

  @override
  bool shouldRepaint(MiniTracePainter old) => true;
}

/// The pulse: the last 8 s of the light signal, scaled to its own range (relative units).
class PulsePainter extends CustomPainter {
  PulsePainter(this.trace, {this.span = 8, this.clock}) : super(repaint: clock);
  final Trace trace;
  final double span;
  final LiveClock? clock;

  @override
  void paint(Canvas canvas, Size size) {
    final end = trace.isEmpty ? 0.0 : (clock?.raw.endFor(trace.t.last) ?? trace.t.last);
    final xs = window(trace, 'ppg', span, end: end);
    if (xs.length < 2) {
      drawText(canvas, 'no pulse reading yet', Offset(0, size.height / 2), chartSans(11, caption));
      return;
    }
    final finite = [for (final e in xs) if (e.$2.isFinite) e.$2];
    final lo = finite.reduce(math.min), hi = finite.reduce(math.max);
    double x(double t) => (t - (end - span)) / span * size.width;
    // more blood under the light lets less of it back: the signal is turned over so a beat rises
    double y(double v) => size.height * .1 + (hi > lo ? (v - lo) / (hi - lo) : .5) * size.height * .8;
    final shader = fadeShader(Offset.zero & size);
    for (final piece in pieces(xs, step: .2)) {
      glowLine(canvas, smoothPath([for (final (t, v) in piece) Offset(x(t), y(v))]), stroke(paperBase, 1.6)..shader = shader, blur: 3);
    }
  }

  @override
  bool shouldRepaint(PulsePainter old) => true;
}

/// Seconds with a value as runs that break where a second is missing or had no value.
List<List<(double, double)>> secondRuns(List<Second> seconds, double? Function(Second s) value) {
  final out = <List<(double, double)>>[];
  var cur = <(double, double)>[];
  Second? prev;
  for (final s in seconds) {
    final v = value(s);
    final jump = prev != null && s.t - prev.t > 1.5;
    if (v == null || jump) {
      if (cur.isNotEmpty) out.add(cur);
      cur = <(double, double)>[];
    }
    if (v != null) cur.add((s.t, v));
    prev = s;
  }
  if (cur.isNotEmpty) out.add(cur);
  return out;
}

/// Stretches with no forehead reading among `seconds`: seconds without shares, and missing ones.
/// With `missing`, the seconds it picks instead (the ears' seconds without a clean reading).
List<(double, double)> noReading(List<Second> seconds, {bool Function(Second s)? missing}) {
  final gap = missing ?? (Second s) => s.quality == SecondQuality.none;
  final out = <(double, double)>[];
  void add(double a, double b) {
    if (out.isNotEmpty && a - out.last.$2 <= 1e-6) {
      out[out.length - 1] = (out.last.$1, math.max(out.last.$2, b));
    } else {
      out.add((a, b));
    }
  }

  Second? prev;
  for (final s in seconds) {
    if (prev != null && s.t - prev.t > 1.5) add(prev.t, s.t - 1);
    if (gap(s)) add(s.t - 1, s.t);
    prev = s;
  }
  return out;
}

/// The least room between two end labels' baselines (ux pass O2).
const labelGap = 13.0;

/// Baselines for labels wanted at `ys`, in the same order: each at least `gap` from its
/// neighbours and, where there is room, inside [top, bottom]. Labels keep their order.
List<double> spreadLabels(List<double> ys, {double gap = labelGap, double top = double.negativeInfinity, double bottom = double.infinity}) {
  final order = [for (var i = 0; i < ys.length; i++) i]..sort((a, b) => ys[a].compareTo(ys[b]));
  final out = List<double>.filled(ys.length, 0);
  var previous = double.negativeInfinity;
  for (final i in order) {
    previous = out[i] = math.max(math.max(ys[i], top), previous + gap);
  }
  var limit = bottom; // pushed past the bottom: the run moves back up, gaps kept
  for (final i in order.reversed) {
    if (out[i] > limit) out[i] = limit;
    limit = out[i] - gap;
  }
  return out;
}

/// Live › Overview's "Last 2 minutes": one line per rhythm, the usual alpha shaded, gaps hatched.
class TwoMinutePainter extends CustomPainter {
  TwoMinutePainter({required this.seconds, required this.shown, this.usual, this.clock}) : super(repaint: clock);

  final List<Second> seconds;
  final Set<String> shown; // bands drawn
  final Map<String, (double, double)>? usual;
  final LiveClock? clock;

  static const x0 = 34.0;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width - x0 - 58;
    final ht = size.height - 26;
    var top = 0.4;
    for (final s in seconds) {
      for (final b in shown) {
        top = math.max(top, s.shares[b] ?? 0);
      }
    }
    final ymax = (top * 10).ceilToDouble() / 10;
    double y(double v) => ht - v / ymax * ht;
    final end = seconds.isEmpty ? 0.0 : (clock?.seconds.endFor(seconds.last.t) ?? seconds.last.t);
    double x(double t) => x0 + (t - (end - secondsSpan)) / secondsSpan * w;

    for (var g = 0.0; g <= ymax + 1e-9; g += .1) {
      canvas.drawLine(Offset(x0, y(g)), Offset(x0 + w, y(g)), stroke(paper(g == 0 ? .12 : .06), 1, round: false));
      drawText(canvas, '${(g * 100).round()}%', Offset(x0 - 8, y(g) + 3), chartMono(10.5), anchor: Anchor.end);
    }
    final alpha = usual?['alpha_share'];
    if (alpha != null) {
      canvas.drawRect(Rect.fromLTRB(x0, y(alpha.$2), x0 + w, y(alpha.$1)), fill(alphaColour.withValues(alpha: .07)));
      drawText(canvas, 'your usual alpha', Offset(x0 + 6, y(alpha.$2) - 5), chartSans(11));
    }
    if (seconds.isEmpty) {
      drawText(canvas, 'no reading yet', Offset(x0 + w / 2, ht / 2), chartSans(11, caption), anchor: Anchor.middle);
    }
    for (final (a, b) in noReading(seconds)) {
      final r = Rect.fromLTRB(math.max(x0, x(a)), 0, math.min(x0 + w, x(b)), ht);
      hatch(canvas, r);
      if (r.width >= 60) {
        final pill = RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(r.center.dx, ht / 2 - 1), width: 72, height: 20), const Radius.circular(10));
        canvas.drawRRect(pill, fill(chipFill));
        canvas.drawRRect(pill, stroke(paper(.12), 1));
        drawText(canvas, 'no reading', Offset(r.center.dx, ht / 2 + 3), chartSans(11), anchor: Anchor.middle);
      }
    }

    final ends = <(String, Offset)>[];
    for (final band in const ['delta', 'gamma', 'theta', 'beta', 'alpha']) {
      if (!shown.contains(band)) continue;
      final colour = bandColours[band]!;
      final faded = band == 'delta' || band == 'gamma';
      final runs = upTo(secondRuns(seconds, (s) => s.shares[band]), end);
      for (final run in runs) {
        final pts = [for (final (t, v) in run) Offset(x(t), y(v))];
        if (pts.length == 1) {
          canvas.drawCircle(pts.single, 1.5, fill(colour));
          continue;
        }
        final path = smoothPath(pts);
        if (band == 'alpha') {
          glowLine(canvas, path, stroke(colour, 2.4));
        } else {
          canvas.drawPath(path, stroke(colour.withValues(alpha: faded ? .5 : .85), 1.5));
        }
      }
      if (runs.isNotEmpty) {
        final (t, v) = runs.last.last;
        ends.add((band, Offset(x(t), y(v))));
      }
    }
    // names at the line ends, nudged apart so they never overlap; the dots stay where they are
    final labelAt = spreadLabels([for (final (_, p) in ends) p.dy + 4], top: 11, bottom: ht);
    for (final (i, (band, p)) in ends.indexed) {
      final colour = bandColours[band]!;
      canvas.drawCircle(p, 3.5, fill(colour));
      drawText(canvas, band, Offset(p.dx + 9, labelAt[i]), chartSans(11, colour));
    }
    for (final (u, t) in const [(0.0, '−2:00'), (.25, '−1:30'), (.5, '−1:00'), (.75, '−0:30'), (1.0, 'now')]) {
      drawText(canvas, t, Offset(x0 + u * w, ht + 18), chartMono(10.5),
          anchor: u == 0 ? Anchor.start : (u == 1 ? Anchor.end : Anchor.middle));
    }
  }

  @override
  bool shouldRepaint(TwoMinutePainter old) => true;
}

/// A rhythm's last 2 minutes inside its usual range (the shaded band), as on Live › Signals: the
/// forehead's share, or with `value` another series of the seconds (the ears', 018).
class SparkPainter extends CustomPainter {
  SparkPainter({required this.seconds, required this.band, this.usual, this.value, this.clock}) : super(repaint: clock);
  final List<Second> seconds;
  final String band;
  final (double, double)? usual;
  final double? Function(Second s)? value;
  final LiveClock? clock;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    const bandTop = 13.0, bandH = 20.0;
    final get = value ?? (Second s) => s.shares[band];
    final end = seconds.isEmpty ? 0.0 : (clock?.seconds.endFor(seconds.last.t) ?? seconds.last.t);
    final runs = upTo(secondRuns(seconds, get), end);
    final values = [for (final r in runs) for (final p in r) p.$2];
    final range = usual ??
        (values.isEmpty
            ? (0.0, 1.0)
            : (values.reduce(math.min) - .01, values.reduce(math.max) + .01));
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(0, bandTop, w, bandH), const Radius.circular(10)),
      fill(paper(usual != null ? .07 : .035)),
    );
    final span = range.$2 - range.$1;
    double y(double v) => (bandTop + bandH - (span > 0 ? (v - range.$1) / span : .5) * bandH).clamp(2, 38);
    double x(double t) => (t - (end - secondsSpan)) / secondsSpan * w;
    final colour = bandColours[band]!;
    for (final (i, run) in runs.indexed) {
      final pts = [for (final (t, v) in run) Offset(x(t), y(v))];
      if (pts.length > 1) glowLine(canvas, smoothPath(pts), stroke(colour, 1.8), blur: 3);
      if (i == runs.length - 1) {
        canvas.drawCircle(pts.last, 4, Paint()..color = colour..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1));
      }
    }
    // hatched where there was no reading
    for (final (a, b) in noReading(seconds, missing: value == null ? null : (s) => get(s) == null)) {
      hatch(canvas, Rect.fromLTRB(math.max(0, x(a)), bandTop - 4, math.min(w, x(b)), bandTop + bandH + 4));
    }
    drawText(canvas, '2 min ago', Offset(0, size.height), chartMono(10.5));
    drawText(canvas, 'now', Offset(w, size.height), chartMono(10.5), anchor: Anchor.end);
  }

  @override
  bool shouldRepaint(SparkPainter old) => true;
}

/// One measure's last 2 minutes on Live › All data (023): the line on its own scale with your usual
/// shaded when there is one, broken where a second had no value; a 0/1 mark as a tick per marked
/// second.
class SeriesSparkPainter extends CustomPainter {
  SeriesSparkPainter({required this.frames, required this.series, this.usual, this.colour = ink, this.mark = false, this.least = 0});
  final List<Frame> frames;
  final String series;
  final double least; // the least span drawn (Measure.least)
  final (double, double)? usual;
  final Color colour;
  final bool mark;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final end = frames.isEmpty ? 0.0 : frames.last.t;
    double x(double t) => (t - (end - secondsSpan)) / secondsSpan * w;
    canvas.drawLine(Offset(0, h - .5), Offset(w, h - .5), stroke(paper(.08), 1, round: false));
    if (mark) {
      for (final f in frames) {
        if ((f.values[series] ?? 0) >= .5) {
          canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x(f.t) - 1.5, h * .25, 2.5, h * .75 - 1), const Radius.circular(1)), fill(colour.withValues(alpha: .75)));
        }
      }
      return;
    }
    final runs = <List<(double, double)>>[];
    Frame? prev;
    for (final f in frames) {
      final v = f.values[series];
      if (v == null || !v.isFinite) {
        prev = null;
        continue;
      }
      if (prev == null || f.t - prev.t > 1.5) runs.add([]);
      runs.last.add((f.t, v));
      prev = f;
    }
    final u = usual;
    final (lo, hi) = roomy([for (final r in runs) for (final p in r) p.$2, if (u != null) ...[u.$1, u.$2]], least: least);
    double y(double v) => h - 3 - (v - lo) / (hi - lo) * (h - 6);
    if (u != null) {
      canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTRB(0, y(u.$2), w, y(u.$1)), const Radius.circular(3)), fill(paper(.08)));
    }
    for (final (i, run) in runs.indexed) {
      final pts = [for (final (t, v) in run) Offset(x(t), y(v))];
      if (pts.length > 1) canvas.drawPath(smoothPath(pts), stroke(colour.withValues(alpha: .9), 1.3));
      if (i == runs.length - 1) canvas.drawCircle(pts.last, 2.5, fill(colour));
    }
  }

  @override
  bool shouldRepaint(SeriesSparkPainter old) => true;
}

/// A sensor's contact over the last 2 minutes on All data: one small cell per second in the colour
/// `colour` gives it (signal quality only), nothing where a second is missing.
class ContactStripPainter extends CustomPainter {
  ContactStripPainter(this.seconds, this.colour);
  final List<Second> seconds;
  final Color Function(Second s) colour;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final end = seconds.isEmpty ? 0.0 : seconds.last.t;
    double x(double t) => (t - (end - secondsSpan)) / secondsSpan * w;
    canvas.drawLine(Offset(0, h - .5), Offset(w, h - .5), stroke(paper(.08), 1, round: false));
    for (final s in seconds) {
      final a = math.max(0.0, x(s.t - 1)), b = x(s.t);
      final inset = b - a > 3 ? .3 : 0.0; // a gap between cells only where they are wide enough
      final r = Rect.fromLTRB(a + inset, h / 2 - 4, b - inset, h / 2 + 4);
      if (r.width > 0) canvas.drawRect(r, fill(colour(s).withValues(alpha: .6)));
    }
  }

  @override
  bool shouldRepaint(ContactStripPainter old) => true;
}

/// Blood oxygen's last 2 minutes (016 stage d2): the far detectors as a line, the near ones (mostly
/// scalp) fainter beside it, around a zero line. Relative units: the scale follows the data.
class OxygenPainter extends CustomPainter {
  OxygenPainter(this.seconds, {this.clock}) : super(repaint: clock);
  final List<Second> seconds;
  final LiveClock? clock;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width - 46, h = size.height - 14; // the line ends name themselves on the right
    final end = seconds.isEmpty ? 0.0 : (clock?.seconds.endFor(seconds.last.t) ?? seconds.last.t);
    final far = upTo(secondRuns(seconds, (s) => s.oxygen.outer), end);
    final near = upTo(secondRuns(seconds, (s) => s.oxygen.inner), end);
    final all = [for (final r in [...far, ...near]) for (final p in r) p.$2.abs()];
    final top = math.max(0.05, all.isEmpty ? 0.05 : all.reduce(math.max) * 1.15);
    double y(double v) => (h / 2 - v / top * (h / 2)).clamp(1, h - 1);
    double x(double t) => (t - (end - secondsSpan)) / secondsSpan * w;
    canvas.drawLine(Offset(0, h / 2), Offset(w, h / 2), stroke(hairline, 1));
    Offset? nearEnd, farEnd;
    for (final run in near) {
      final pts = [for (final (t, v) in run) Offset(x(t), y(v))];
      if (pts.length > 1) canvas.drawPath(smoothPath(pts), stroke(inkSoft, 1.1));
      if (pts.isNotEmpty) nearEnd = pts.last;
    }
    for (final run in far) {
      final pts = [for (final (t, v) in run) Offset(x(t), y(v))];
      if (pts.length > 1) glowLine(canvas, smoothPath(pts), stroke(ink, 1.6), blur: 2);
      if (pts.isNotEmpty) farEnd = pts.last;
    }
    if (farEnd != null) {
      var fy = farEnd.dy + 4, ny = (nearEnd?.dy ?? -99) + 4;
      if ((fy - ny).abs() < 12) (fy, ny) = fy <= ny ? (ny - 12, ny) : (fy, fy - 12); // never on top of each other
      drawText(canvas, 'deeper', Offset(w + 6, fy), chartMono(10.5, ink));
      if (nearEnd != null) drawText(canvas, 'scalp', Offset(w + 6, ny), chartMono(10.5, inkSoft));
    }
    drawText(canvas, '2 min ago', Offset(0, size.height), chartMono(10.5));
    drawText(canvas, 'now', Offset(w, size.height), chartMono(10.5), anchor: Anchor.end);
  }

  @override
  bool shouldRepaint(OxygenPainter old) => true;
}

/// One stretch of the SIGNAL row: [a, b) and the share of it with a forehead reading.
typedef QualityCell = (double a, double b, double ratio);

/// What a session timeline draws, from this session (Live) or a past one (Look back).
class TimelineData {
  const TimelineData({
    required this.start,
    required this.end,
    this.checkins = const [],
    this.cells = const [],
    this.observations = const [],
    this.marks = const [],
    this.minutes = const [],
    this.usual,
  });

  /// A past (or this) session, as Look back has it.
  factory TimelineData.of(Lookback l) => TimelineData(
        start: l.started,
        end: l.end,
        checkins: l.checkins,
        cells: [
          for (final m in l.minutes)
            if (math.min(m.t + 60, l.end) > m.t)
              (m.t, math.min(m.t + 60, l.end), m.nGood / math.max(1.0, math.min(60.0, l.end - math.max(m.t, l.started)))),
        ],
        observations: l.observations,
        marks: l.marks,
        minutes: l.minutes,
        usual: l.usual,
      );

  /// This session on Live: the engine's view of it so far plus what arrived since.
  factory TimelineData.live(MonitorState s) {
    final cur = s.current;
    final lastT = s.seconds.isEmpty ? s.now : s.seconds.last.t;
    final start = cur?.started ?? (s.started > 0 ? s.started : (s.seconds.isEmpty ? s.now : s.seconds.first.t - 1));
    final end = [s.now, lastT, if (cur != null) cur.end].reduce(math.max);
    final cells = <QualityCell>[...?(cur == null ? null : TimelineData.of(cur).cells)];
    final after = cur == null || cur.minutes.isEmpty ? double.negativeInfinity : cur.minutes.last.t + 60;
    final groups = <double, List<Second>>{};
    for (final x in s.seconds) {
      if (x.t - 1 >= after) groups.putIfAbsent((x.t - 1) / 60 ~/ 1 * 60.0, () => []).add(x);
    }
    for (final e in groups.entries) {
      final good = e.value.where((x) => x.quality != SecondQuality.none).length;
      cells.add((e.key, e.value.last.t, good / e.value.length));
    }
    bool near(double a, double b) => (a - b).abs() < 2;
    final earlier = cur?.checkins ?? const <CheckinSeen>[];
    final earlierMarks = cur?.marks ?? const <MarkSeen>[];
    final earlierObs = cur?.observations ?? const <ObservationSeen>[];
    return TimelineData(
      start: start,
      end: end,
      checkins: [...earlier, for (final c in s.checkins) if (!earlier.any((e) => near(e.t, c.t))) c],
      cells: cells,
      observations: [
        ...earlierObs,
        for (final o in s.observations)
          if (!earlierObs.any((e) => e.series == o.series && near(e.start, o.start))) o,
      ],
      marks: [...earlierMarks, for (final m in s.marks) if (!earlierMarks.any((e) => near(e.t, m.t) && e.label == m.label)) m],
      usual: s.usual,
    );
  }

  final double start;
  final double end;
  final List<CheckinSeen> checkins;
  final List<QualityCell> cells;
  final List<ObservationSeen> observations;
  final List<MarkSeen> marks;
  final List<Minute> minutes;
  final Map<String, (double, double)>? usual;
}

/// A check-in's answer on a timeline (ux pass S2): where it starts, in which lane (0 beside its
/// dot, 1 under it), how wide it may be drawn, and whether it was cut short.
class LaneLabel {
  const LaneLabel(this.text, this.dot, this.x, this.lane, this.width, {this.cut = false});
  final String text;
  final double dot; // the dot's x
  final double x;
  final int lane;
  final double width;
  final bool cut; // shown shortened: the whole answer shows on hover
}

/// Each answer beside its dot while it fits before the next dot; else under its dot while that
/// lane is free; else beside it, cut short (its whole text on hover). Never one over another.
List<LaneLabel> laneLabels(List<CheckinSeen> checkins, double Function(double t) x, double right, TextStyle style, {double pad = 9}) {
  final sorted = [...checkins]..sort((a, b) => a.t.compareTo(b.t));
  final out = <LaneLabel>[];
  var under = double.negativeInfinity; // where lane 1's last label ends
  for (final (i, c) in sorted.indexed) {
    final text = c.answer ?? 'check-in';
    final at = x(c.t);
    final width = textWidth(text, style);
    final next = i + 1 < sorted.length ? x(sorted[i + 1].t) - 8 : right;
    if (at + pad + width <= next) {
      out.add(LaneLabel(text, at, at + pad, 0, width));
    } else if (at - 3 >= under + 10 && at - 3 + width <= right) {
      out.add(LaneLabel(text, at, at - 3, 1, width));
      under = at - 3 + width;
    } else {
      out.add(LaneLabel(text, at, at + pad, 0, math.max(0.0, next - at - pad), cut: true));
    }
  }
  return out;
}

/// The person's check-ins: every dot, then each answer in its lane.
void _checkins(Canvas canvas, List<LaneLabel> labels, double y, double laneGap, double r, TextStyle style) {
  for (final l in labels) {
    canvas.drawCircle(Offset(l.dot, y), r, fill(ink));
  }
  for (final l in labels) {
    if (l.width < 18) continue; // no room even for a word: the dot's hover says it
    drawText(canvas, l.text, Offset(l.x, y + l.lane * laneGap + 4), style, maxWidth: l.width);
  }
}

/// Where hovering shows a cut answer in full: the label's room and its dot.
List<(Rect, String)> _hovers(List<LaneLabel> labels, double y, double r) => [
      for (final l in labels)
        if (l.cut) (Rect.fromLTRB(l.dot - r - 2, y - 9, math.max(l.dot + r + 2, l.x + l.width), y + 9), l.text),
    ];

void _qualityCell(Canvas canvas, Rect r, double ratio) {
  if (r.width <= 0) return;
  if (ratio >= .75) {
    canvas.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(2)), fill(scopeGreen.withValues(alpha: .38)));
  } else if (ratio >= .5) {
    canvas.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(2)), fill(fairAmber.withValues(alpha: .38)));
  } else {
    hatch(canvas, r, radius: 2, alpha: .2);
  }
}

void _events(Canvas canvas, TimelineData d, double x0, double x1, double y, double Function(double) x, {required double end, bool line = true}) {
  if (line) canvas.drawLine(Offset(x0, y), Offset(x1, y), stroke(paper(.15), 1, round: false));
  for (final o in d.observations) {
    final a = x(o.start), b = x(o.end ?? end);
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTRB(a, y - 4.5, math.max(b, a + 8), y + 4.5), const Radius.circular(4.5)),
      fill(accent.withValues(alpha: .6)),
    );
  }
  for (final m in d.marks) {
    final c = Offset(x(m.t), y);
    if (m.label == mismatch) {
      canvas.drawPath(diamondPath(c, 6), fill(canvasDeep));
      canvas.drawPath(diamondPath(c, 6), stroke(accent, 1.4));
    } else {
      canvas.drawPath(diamondPath(c, 6), fill(accent));
    }
  }
}

/// Live › Signals' "This session": YOU, SIGNAL and EVENTS from the start to now.
class SessionPainter extends CustomPainter {
  SessionPainter(this.data);
  final TimelineData data;

  static const x0 = 64.0;
  static const laneGap = 14.0;
  static final labelStyle = chartSans(11);

  double Function(double t) _x(double w) {
    final span = math.max(1.0, data.end - data.start);
    return (t) => x0 + ((t - data.start) / span).clamp(0.0, 1.0) * (w - x0 - 8);
  }

  static double _you(double h) => h * .13;

  List<LaneLabel> labels(Size size) => laneLabels(data.checkins, _x(size.width), size.width, labelStyle);

  /// Where a cut answer shows in full on hover.
  List<(Rect, String)> hovers(Size size) => _hovers(labels(size), _you(size.height), 4.5);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final x = _x(w);
    final now = x(data.end);
    final h = size.height;
    final you = _you(h), signal = h * .53, events = h * .76, ticks = h;

    drawText(canvas, 'YOU', Offset(0, you + 4), chartMono(10.5));
    _checkins(canvas, labels(size), you, laneGap, 4.5, labelStyle);
    drawText(canvas, 'SIGNAL', Offset(0, signal + 4), chartMono(10.5));
    for (final (a, b, ratio) in data.cells) {
      _qualityCell(canvas, Rect.fromLTRB(x(a) + .75, signal - 4, x(b) - .75, signal + 4), ratio);
    }
    drawText(canvas, 'EVENTS', Offset(0, events + 4), chartMono(10.5));
    _events(canvas, data, x0, now, events, x, end: data.end);
    canvas.drawCircle(Offset(now, events), 5, Paint()..color = ink..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.5));
    drawText(canvas, clockOf(data.start), Offset(x0, ticks), chartMono(10.5));
    drawText(canvas, 'now · ${clockOf(data.end)}', Offset(now, ticks), chartMono(10.5), anchor: Anchor.end);
  }

  @override
  bool shouldRepaint(SessionPainter old) => true;
}

/// Look back's timeline: YOU first, then SIGNAL, HEART and ALPHA against the usual range, EVENTS.
class LookbackPainter extends CustomPainter {
  LookbackPainter(this.data);
  final TimelineData data;

  static const x0 = 96.0;
  static const scale = 84.0; // room on the right for each row's range ("58–72 bpm")
  static final labelStyle = chartSans(12, inkBody);

  double Function(double t) _x(double w) {
    final span = math.max(1.0, data.end - data.start);
    return (t) => x0 + ((t - data.start) / span).clamp(0.0, 1.0) * (w - x0 - scale);
  }

  static double _you(double h) => 30 * h / 330;

  List<LaneLabel> labels(Size size) => laneLabels(data.checkins, _x(size.width), size.width - scale, labelStyle, pad: 12);

  /// Where a cut answer shows in full on hover.
  List<(Rect, String)> hovers(Size size) => _hovers(labels(size), _you(size.height), 6);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width - scale; // the timeline's right edge
    final k = size.height / 330; // the mockup's rows, spread over the height there is
    final rows = {'YOU': 30 * k, 'SIGNAL': 84 * k, 'HEART': 140 * k, 'ALPHA': 214 * k, 'EVENTS': 288 * k};
    for (final e in rows.entries) {
      drawText(canvas, e.key, Offset(0, e.value + 4), chartMono(10.5));
    }
    final span = math.max(1.0, data.end - data.start);
    final x = _x(size.width);

    // the person's check-ins, first
    final you = rows['YOU']!;
    canvas.drawLine(Offset(x0, you), Offset(w, you), stroke(paper(.08), 1, round: false));
    _checkins(canvas, labels(size), you, 18 * k, 6, labelStyle);
    if (data.checkins.isEmpty) drawText(canvas, 'no check-ins this session', Offset(x0 + 8, you + 4), chartSans(11, caption));

    // the signal, minute by minute
    final signal = rows['SIGNAL']!;
    for (final (a, b, ratio) in data.cells) {
      _qualityCell(canvas, Rect.fromLTRB(x(a) + .6, signal - 4, x(b) - .6, signal + 4), ratio);
    }

    // heart and alpha: minute medians inside the usual range (shaded), the band's span on the right
    for (final (row, series, colour) in [('HEART', 'hr_bpm', ink), ('ALPHA', 'alpha_above', alphaColour)]) {
      _usualRow(canvas, data.minutes, series, colour, y0: rows[row]!, k: k, x: x, spans: [(x0, w)], right: size.width, usual: data.usual?[series]);
    }

    // events
    final events = rows['EVENTS']!;
    _events(canvas, data, x0, w, events, x, end: data.end);

    final ticks = size.height - 2;
    for (final u in const [0.0, .25, .5, .75, 1.0]) {
      drawText(canvas, clockOf(data.start + u * span), Offset(x0 + u * (w - x0), ticks), chartMono(10.5),
          anchor: u == 0 ? Anchor.start : (u == 1 ? Anchor.end : Anchor.middle));
    }
  }

  @override
  bool shouldRepaint(LookbackPainter old) => true;
}

/// One series' minute medians inside its usual range (the shaded band, one per span of x), with
/// what the band spans on the right; the line breaks where a minute is missing. Look back's HEART
/// and ALPHA rows, and the Day's HEART.
void _usualRow(
  Canvas canvas,
  List<Minute> minutes,
  String series,
  Color colour, {
  required double y0,
  required double k,
  required double Function(double t) x,
  required List<(double, double)> spans,
  required double right,
  (double, double)? usual,
}) {
  for (final (a, b) in spans) {
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTRB(a, y0 - 14, b, y0 + 14), Radius.circular(math.min(14, (b - a) / 2))),
      fill(paper(usual != null ? .06 : .03)),
    );
  }
  final counted = [for (final m in minutes) if (m.nGood >= 30 && m.values[series] != null) m];
  if (counted.isEmpty) return;
  final values = [for (final m in counted) m.values[series]!];
  final range = usual ?? (values.reduce(math.min) - 1e-3, values.reduce(math.max) + 1e-3);
  drawText(canvas, rowRange(series, range), Offset(right, y0 + 4), chartMono(10.5), anchor: Anchor.end);
  final r = range.$2 - range.$1;
  double y(double v) => (y0 + 14 - (r > 0 ? (v - range.$1) / r : .5) * 28).clamp(y0 - 30 * k, y0 + 30 * k);
  _minuteLines(canvas, counted, series, colour, x, y);
}

/// A series' minute medians as lines, broken where a minute is missing; a lone minute is a dot.
void _minuteLines(Canvas canvas, List<Minute> minutes, String series, Color colour, double Function(double t) x, double Function(double v) y,
    {bool glow = true, double width = 1.6}) {
  final runs = <List<Offset>>[];
  Minute? prev;
  for (final m in minutes) {
    final v = m.values[series];
    if (v == null) continue;
    final p = Offset(x(m.t + 30), y(v));
    if (prev == null || m.t - prev.t > 60) {
      runs.add([p]);
    } else {
      runs.last.add(p);
    }
    prev = m;
  }
  for (final run in runs) {
    if (run.length == 1) {
      canvas.drawCircle(run.single, 2, fill(colour));
    } else if (glow) {
      glowLine(canvas, smoothPath(run), stroke(colour, width), blur: 2.5);
    } else {
      canvas.drawPath(smoothPath(run), stroke(colour, width));
    }
  }
}

/// A day's stretches on one line (019): each stretch gets its share of the width (at least
/// `least`) and each gap between them a fixed `gap`, drawn empty: the hours between sittings are
/// never stretched across the chart.
class DayAxis {
  DayAxis(List<(double, double)> segments, double x0, double x1, {double gap = 28, double least = 24})
      : parts = _layout(segments, x0, x1, gap, least);

  /// Each stretch: its start and end on the engine clock, then on the chart.
  final List<(double a, double b, double xa, double xb)> parts;

  static List<(double, double, double, double)> _layout(List<(double, double)> segs, double x0, double x1, double gap, double least) {
    if (segs.isEmpty) return const [];
    final room = math.max(0.0, x1 - x0 - gap * (segs.length - 1));
    final lengths = [for (final (a, b) in segs) math.max(0.0, b - a)];
    final total = lengths.fold(0.0, (s, d) => s + d);
    var widths = [for (final d in lengths) total > 0 ? d / total * room : room / segs.length];
    final small = [for (final w in widths) w < least];
    if (small.contains(true) && small.contains(false)) {
      final fixed = small.where((s) => s).length * least;
      final big = [for (final (i, d) in lengths.indexed) if (!small[i]) d].fold(0.0, (s, d) => s + d);
      widths = [for (final (i, d) in lengths.indexed) small[i] ? least : d / big * (room - fixed)];
    }
    final out = <(double, double, double, double)>[];
    var x = x0;
    for (final (i, (a, b)) in segs.indexed) {
      out.add((a, b, x, x + widths[i]));
      x += widths[i] + gap;
    }
    return out;
  }

  /// Where `t` falls on the chart; a time between stretches is held at the end of the one before.
  double x(double t) {
    if (parts.isEmpty) return 0;
    if (t <= parts.first.$1) return parts.first.$3;
    for (final (i, (a, b, xa, xb)) in parts.indexed) {
      if (t > b) continue;
      if (t < a) return parts[i - 1].$4;
      return xa + (b > a ? (t - a) / (b - a) : 0) * (xb - xa);
    }
    return parts.last.$4;
  }
}

/// A note's flag text on the Day: its first line, cut at a word near `most` characters.
String flagText(String text, {int most = 34}) {
  final line = text.split('\n').first.trim();
  if (line.length <= most) return line;
  final cut = line.lastIndexOf(' ', most);
  return '${line.substring(0, cut > most ~/ 2 ? cut : most).trimRight()}…';
}

/// The minutes the Day view draws `m` from, as (minute start, median): every minute that has it;
/// for a measure made from the brain signal, only the minutes with 30 or more clean seconds, as
/// for the rhythms (movement, heart, light and battery are their own and keep every minute).
List<(double, double)> laneValues(Day day, Measure m) {
  final brain = const {'FOREHEAD', 'EARS', 'AF7', 'AF8', 'TP9', 'TP10', 'EYES'}.contains(groupOf(m.id)?.lane);
  return [
    for (final x in day.minutes)
      if (x.values[m.id] != null && (!brain || x.nGood >= 30)) (x.t, x.values[m.id]!),
  ];
}

/// The Day view (019): YOU (notes as flags, check-ins, marks), SIGNAL, RHYTHMS (theta, alpha and
/// beta of the forehead, or of the ears, against the usual alpha; or any one measure chosen with
/// Show, 023), HEART, BLOOD OXYGEN (Experimental: far and near, relative) and EVENTS, across the
/// day's sittings, with the gaps between sittings left empty.
class DayPainter extends CustomPainter {
  DayPainter(this.day, {this.ears = false, this.lit, this.measure});
  final Day day;
  final bool ears; // the rhythms of the ears instead of the forehead
  final int? lit; // the note whose card is open, its flag in the accent
  final Measure? measure; // one measure in the rhythms lane instead of the rhythms

  static const x0 = 104.0;
  static const scale = 84.0; // room on the right for each row's range
  static const laneGap = 16.0;
  static final checkinStyle = chartSans(12, inkBody);
  static final noteStyle = chartSans(12, ink);

  /// The notes in time order; a note's index everywhere is its place here.
  late final List<JournalNote> notes = [...day.notes]..sort((a, b) => a.t.compareTo(b.t));

  DayAxis axis(Size size) => DayAxis(day.segments, x0, size.width - scale);

  static double _k(Size size) => size.height / 440;
  static double notesY(Size size) => 22 * _k(size);
  static double _youY(Size size) => 56 * _k(size);

  List<LaneLabel> _noteLabels(Size size) => laneLabels(
        [for (final n in notes) CheckinSeen(n.t, answer: flagText(n.text))],
        axis(size).x,
        size.width, // the YOU row has no range on the right: its words may use that room
        noteStyle,
        pad: 13,
      );

  /// The check-in answers; the marks on the same line stop them as another dot would.
  List<LaneLabel> _checkinLabels(Size size) => [
        for (final l in laneLabels(
          [...day.checkins, for (final m in day.marks) CheckinSeen(m.t, answer: '')],
          axis(size).x,
          size.width,
          checkinStyle,
          pad: 11,
        ))
          if (l.text.isNotEmpty) l,
      ];

  /// Where each note's flag and words can be hovered or clicked, by its index in `notes`.
  List<(Rect, int)> noteHits(Size size) {
    final y = notesY(size);
    final labels = _noteLabels(size);
    return [
      for (final (i, l) in labels.indexed)
        (Rect.fromLTRB(l.dot - 6, y - 12, math.max(l.dot + 12, l.x + l.width), y + (l.lane == 1 ? laneGap : 0) + 8), i),
    ];
  }

  /// Where hovering shows a cut check-in answer in full.
  List<(Rect, String)> hovers(Size size) => _hovers(_checkinLabels(size), _youY(size), 5);

  @override
  void paint(Canvas canvas, Size size) {
    final k = _k(size);
    final ax = axis(size);
    final x = ax.x;
    final right = size.width - scale;
    final spans = [for (final p in ax.parts) (p.$3, p.$4)];
    final rows = {'SIGNAL': 100 * k, 'RHYTHMS': 174 * k, 'HEART': 254 * k, 'BLOOD OXYGEN': 320 * k, 'EVENTS': 386 * k};
    final notesAt = notesY(size), youAt = _youY(size);

    drawText(canvas, 'YOU', Offset(0, (notesAt + youAt) / 2 + 4), chartMono(10.5));
    final m = measure;
    for (final e in rows.entries) {
      if (e.key == 'RHYTHMS' && m != null) continue; // the chosen measure names itself
      drawText(canvas, e.key, Offset(0, e.value + 4), chartMono(10.5));
    }
    if (m == null) {
      drawText(canvas, ears ? 'behind the ears' : 'forehead', Offset(0, rows['RHYTHMS']! + 19), chartSans(11, caption));
    } else {
      _laneLabel(canvas, m, rows['RHYTHMS']!, k);
    }
    drawText(canvas, 'Experimental', Offset(0, rows['BLOOD OXYGEN']! + 19), chartSans(11, accentText));

    // the person's own: notes as flags, then check-ins and marks
    for (final (a, b) in spans) {
      canvas.drawLine(Offset(a, youAt), Offset(b, youAt), stroke(paper(.08), 1, round: false));
    }
    for (final (i, l) in _noteLabels(size).indexed) {
      final colour = i == lit ? accent : ink;
      final y = notesAt;
      canvas.drawLine(Offset(l.dot, y + 7), Offset(l.dot, y - 9), stroke(colour, 1.3));
      canvas.drawPath(
        Path()
          ..moveTo(l.dot, y - 9)
          ..lineTo(l.dot + 8, y - 6)
          ..lineTo(l.dot, y - 3)
          ..close(),
        fill(colour),
      );
      if (l.width >= 18) drawText(canvas, l.text, Offset(l.x, y + l.lane * laneGap + 4), noteStyle, maxWidth: l.width);
    }
    for (final m in day.marks) {
      final c = Offset(x(m.t), youAt);
      if (m.label == mismatch) {
        canvas.drawPath(diamondPath(c, 6), fill(canvasDeep));
        canvas.drawPath(diamondPath(c, 6), stroke(accent, 1.4));
      } else {
        canvas.drawPath(diamondPath(c, 6), fill(accent));
      }
    }
    _checkins(canvas, _checkinLabels(size), youAt, laneGap, 5, checkinStyle);
    if (notes.isEmpty && day.checkins.isEmpty && day.marks.isEmpty) {
      drawText(canvas, 'no notes or check-ins this day', Offset(x0 + 8, youAt + 4), chartSans(11, caption));
    }

    // the signal, minute by minute
    final signal = rows['SIGNAL']!;
    for (final m in day.minutes) {
      _qualityCell(canvas, Rect.fromLTRB(x(m.t) + .6, signal - 4, x(m.t + 60) - .6, signal + 4), m.nGood / 60);
    }

    if (m == null) {
      _rhythms(canvas, rows['RHYTHMS']!, k, x, spans, size.width);
    } else {
      _measure(canvas, m, rows['RHYTHMS']!, k, x, spans, size.width);
    }
    _usualRow(canvas, day.minutes, 'hr_bpm', ink, y0: rows['HEART']!, k: k, x: x, spans: spans, right: size.width, usual: day.usual?['hr_bpm']);
    _oxygen(canvas, rows['BLOOD OXYGEN']!, x, spans, size.width);

    final events = rows['EVENTS']!;
    for (final (a, b) in spans) {
      canvas.drawLine(Offset(a, events), Offset(b, events), stroke(paper(.15), 1, round: false));
    }
    final last = ax.parts.isEmpty ? day.end : ax.parts.last.$2;
    _events(canvas, TimelineData(start: day.start, end: last, observations: day.observations), x0, right, events, x, end: last, line: false);

    _ticks(canvas, ax, size.height - 2);
  }

  /// Theta, alpha and beta of the forehead (or the ears) on one scale, the usual alpha shaded.
  void _rhythms(Canvas canvas, double y0, double k, double Function(double) x, List<(double, double)> spans, double width) {
    final half = 34 * k;
    final prefix = ears ? 'ears_' : '';
    final usual = day.usual?['${prefix}alpha_share'];
    for (final (a, b) in spans) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTRB(a, y0 - half, b, y0 + half), Radius.circular(math.min(12, (b - a) / 2))),
        fill(paper(.03)),
      );
    }
    final counted = [for (final m in day.minutes) if (m.nGood >= 30) m];
    final values = [
      for (final m in counted)
        for (final band in countedBands)
          if (m.values['$prefix${band}_share'] != null) m.values['$prefix${band}_share']!,
      if (usual != null) ...[usual.$1, usual.$2],
    ];
    if (values.length <= (usual == null ? 0 : 2)) {
      drawText(canvas, ears ? 'no clean ear readings this day' : 'no rhythm readings this day', Offset(x0 + 8, y0 + 4), chartSans(11, caption));
      return;
    }
    final lo = math.max(0.0, ((values.reduce(math.min) - .01) * 20).floorToDouble() / 20);
    final hi = ((values.reduce(math.max) + .01) * 20).ceilToDouble() / 20;
    double y(double v) => y0 + half - (v - lo) / (hi - lo) * 2 * half;
    if (usual != null) {
      for (final (a, b) in spans) {
        canvas.drawRect(Rect.fromLTRB(a, y(usual.$2), b, y(usual.$1)), fill(alphaColour.withValues(alpha: .08)));
      }
    }
    for (final band in const ['theta', 'beta', 'alpha']) {
      _minuteLines(canvas, counted, '$prefix${band}_share', bandColours[band]!, x, y, glow: band == 'alpha', width: band == 'alpha' ? 1.8 : 1.3);
    }
    drawText(canvas, '${(lo * 100).round()}–${(hi * 100).round()}%', Offset(width, y0 - half + 10), chartMono(10.5), anchor: Anchor.end);
    for (final (i, band) in const ['alpha', 'theta', 'beta'].indexed) {
      drawText(canvas, band, Offset(width, y0 - half + 27 + i * 14), chartSans(11, bandColours[band]!), anchor: Anchor.end);
    }
  }

  /// The chosen measure's name at the lane's left: where it comes from in capitals, the name (on
  /// two lines when it needs them), its unit, and "Experimental" where it is.
  void _laneLabel(Canvas canvas, Measure m, double y0, double k) {
    final half = 34 * k;
    final group = groupOf(m.id)!;
    final lines = <(String, TextStyle)>[
      (group.lane, chartMono(10.5)),
      for (final l in wrapText(m.name, chartSans(11.5, ink), x0 - 12, lines: 2)) (l, chartSans(11.5, ink)),
      if (m.laneUnit.isNotEmpty) (m.laneUnit, chartSans(11, caption)),
      if (m.experimental) ('Experimental', chartSans(11, accentText)),
    ];
    var y = y0 - half + 10;
    for (final (text, style) in lines) {
      drawText(canvas, text, Offset(0, y), style, maxWidth: x0 - 8);
      y += 14;
    }
  }

  /// One measure's minute medians on its own scale, your usual shaded when there is one; a change
  /// around zero (blood oxygen) gets its zero line.
  void _measure(Canvas canvas, Measure m, double y0, double k, double Function(double) x, List<(double, double)> spans, double width) {
    final half = 34 * k;
    for (final (a, b) in spans) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTRB(a, y0 - half, b, y0 + half), Radius.circular(math.min(12, (b - a) / 2))),
        fill(paper(.03)),
      );
    }
    final values = laneValues(day, m);
    if (values.isEmpty) {
      drawText(canvas, 'no readings of this measure this day', Offset(x0 + 8, y0 + 4), chartSans(11, caption));
      return;
    }
    final usual = day.usual?[m.id];
    final (lo, hi) = roomy([for (final (_, v) in values) v, if (usual != null) ...[usual.$1, usual.$2], if (m.signed) 0], least: m.least);
    double y(double v) => y0 + half - 4 - (v - lo) / (hi - lo) * (2 * half - 8);
    final colour = m.band == null ? ink : bandColours[m.band]!;
    if (usual != null) {
      for (final (a, b) in spans) {
        canvas.drawRect(Rect.fromLTRB(a, y(usual.$2), b, y(usual.$1)), fill((m.band == null ? paperBase : colour).withValues(alpha: .08)));
      }
    }
    if (m.signed) {
      for (final (a, b) in spans) {
        canvas.drawLine(Offset(a + 4, y(0)), Offset(b - 4, y(0)), stroke(hairline, 1));
      }
    }
    final minutes = [for (final (t, v) in values) Minute(t, 60, {m.id: v})];
    _minuteLines(canvas, minutes, m.id, colour, x, y, width: 1.6);
    // the scale's ends on the right, in the measure's own units
    drawText(canvas, m.format(hi), Offset(width, y0 - half + 10), chartMono(10.5), anchor: Anchor.end);
    drawText(canvas, m.format(lo), Offset(width, y0 + half - 2), chartMono(10.5), anchor: Anchor.end);
  }

  /// Blood oxygen: the far detectors as a line, the near ones (mostly scalp) fainter, around zero.
  void _oxygen(Canvas canvas, double y0, double Function(double) x, List<(double, double)> spans, double width) {
    for (final (a, b) in spans) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTRB(a, y0 - 14, b, y0 + 14), Radius.circular(math.min(14, (b - a) / 2))),
        fill(paper(.03)),
      );
      canvas.drawLine(Offset(a + 4, y0), Offset(b - 4, y0), stroke(hairline, 1));
    }
    final all = [
      for (final m in day.minutes)
        for (final s in const ['hbo_far', 'hbo_near'])
          if (m.values[s] != null) m.values[s]!.abs(),
    ];
    if (all.isEmpty) {
      drawText(canvas, 'no light readings this day', Offset(x0 + 8, y0 + 4), chartSans(11, caption));
      return;
    }
    final top = math.max(0.05, all.reduce(math.max) * 1.1);
    double y(double v) => (y0 - v / top * 13).clamp(y0 - 14, y0 + 14);
    _minuteLines(canvas, day.minutes, 'hbo_near', inkSoft, x, y, glow: false, width: 1.1);
    _minuteLines(canvas, day.minutes, 'hbo_far', ink, x, y, width: 1.4);
    drawText(canvas, 'deeper', Offset(width, y0 - 2), chartMono(10.5, ink), anchor: Anchor.end);
    drawText(canvas, 'scalp', Offset(width, y0 + 11), chartMono(10.5, inkSoft), anchor: Anchor.end);
  }

  /// Clock times under the stretches: each one's start, the last one's end, then whole hours
  /// where they fit; a label that would touch another is left out.
  void _ticks(Canvas canvas, DayAxis ax, double y) {
    final style = chartMono(10.5);
    final taken = <(double, double)>[];
    void label(double t, double at, Anchor anchor) {
      final text = clockOf(t);
      final w = textWidth(text, style);
      final a = switch (anchor) { Anchor.start => at, Anchor.end => at - w, Anchor.middle => at - w / 2 };
      if (taken.any((r) => a < r.$2 + 10 && a + w > r.$1 - 10)) return;
      taken.add((a, a + w));
      drawText(canvas, text, Offset(at, y), style, anchor: anchor);
    }

    if (ax.parts.isEmpty) return;
    label(ax.parts.last.$2, ax.parts.last.$4, Anchor.end);
    for (final (a, _, xa, _) in ax.parts) {
      label(a, xa, Anchor.start);
    }
    for (final (a, b, _, _) in ax.parts) {
      for (var h = (a / 3600).ceilToDouble() * 3600; h < b; h += 3600) {
        if (h - a > 600 && b - h > 600) label(h, ax.x(h), Anchor.middle);
      }
    }
  }

  @override
  bool shouldRepaint(DayPainter old) => true;
}

/// A Look back row's scale (ux pass B2): what its band spans, "58–72 bpm" or "15–31%".
String rowRange(String series, (double, double) range) => switch (series) {
      'hr_bpm' => '${range.$1.round()}–${range.$2.round()} bpm',
      'alpha_above' => '${timesBackground(range.$1)}–${timesBackground(range.$2)}', // 039
      _ => '${(range.$1 * 100).round()}–${(range.$2 * 100).round()}%',
    };

/// A timeline drawn by `painter`, with each cut answer's full text on hover (ux pass S2).
class TimelineView extends StatelessWidget {
  const TimelineView({super.key, required this.painter, required this.hovers});
  final CustomPainter painter;
  final List<(Rect, String)> Function(Size size) hovers;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final size = box.biggest;
        return Stack(children: [
          Positioned.fill(child: CustomPaint(painter: painter)),
          for (final (i, (rect, text)) in hovers(size).indexed)
            Positioned.fromRect(
              rect: rect,
              child: Tooltip(key: Key('hover-$i'), message: text, child: const SizedBox.expand()),
            ),
        ]);
      });
}
