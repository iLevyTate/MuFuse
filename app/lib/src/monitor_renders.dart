// The headband on a head, rendered (020): the owner's Blender renders as the picture, and each
// sensor's live state drawn on top where it really sits. The pictures carry no colours of their
// own, so they can never disagree with the signal. Positions are fractions of the square render,
// measured on the renders with status dots (`mufuse-blender-renders/with-status`).

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'monitor_head.dart';
import 'monitor_paint.dart';
import 'monitor_parts.dart';
import 'theme.dart';

enum HeadView { top, front, left, back, right }

class RenderSpec {
  const RenderSpec(this.asset, this.label, this.sensors, {this.light, this.reach = const {}, this.scalp});
  final String asset;
  final String label; // the view's name, for the switch under the picture
  final Map<String, Offset> sensors; // sensor -> where it sits, as fractions of the render
  final Offset? light; // the light sensors' pod, when the view shows it
  final Map<String, double> reach; // a longer leader, as a fraction, where a label would sit on the strap
  final Rect? scalp; // the scalp as an oval (fractions): the map's colour stays on it
}

// Fractions of each render, cropped square around the head (positions measured on the owner's
// status renders, then moved into the crop).
const renderSpecs = <HeadView, RenderSpec>{
  HeadView.top: RenderSpec(
    'assets/renders/band-top.webp',
    'Above',
    {
      'AF7': Offset(.2170, .2275),
      'AF8': Offset(.7817, .2275),
      'TP9': Offset(.1699, .7346),
      'TP10': Offset(.8301, .7346),
    },
    light: Offset(.5007, .0889),
    scalp: Rect.fromLTRB(.155, .085, .845, .97),
  ),
  HeadView.front: RenderSpec(
    'assets/renders/band-front.webp',
    'Front',
    {'AF8': Offset(.2458, .3242), 'AF7': Offset(.7542, .3230)},
  ),
  HeadView.left: RenderSpec(
    'assets/renders/band-left.webp',
    'Left',
    {'AF7': Offset(.2432, .3280), 'TP9': Offset(.7088, .4349)},
    reach: {'TP9': .2, 'AF7': .14},
  ),
  HeadView.back: RenderSpec(
    'assets/renders/band-back.webp',
    'Back',
    {'TP9': Offset(.1929, .4378), 'TP10': Offset(.8058, .4378)},
  ),
  HeadView.right: RenderSpec(
    'assets/renders/band-right.webp',
    'Right',
    {'AF8': Offset(.7574, .3300), 'TP10': Offset(.2906, .4372)},
    reach: {'TP10': .2, 'AF8': .14},
  ),
};

/// One view of the headband with the sensors' live marks: a dot in the contact's colour, a dashed
/// ring for a sensor that is not counted this second, and its name and word beside it.
class HeadRender extends StatelessWidget {
  const HeadRender({
    super.key,
    required this.view,
    required this.marks,
    this.labels = true,
    this.hearing = false,
    this.lit = false,
    this.note = '',
    this.activity,
    this.activityColour = ink,
    this.band = '',
    this.paintKey,
    this.level,
    this.repaint,
  });

  /// What each sensor picks up right now, 0 to 1 (025): its circle swells and brightens with it.
  /// Asked at every paint; null for a sensor that does not count now.
  final double? Function(String sensor)? level;
  final Listenable? repaint; // repaints the marks when the live clock moves

  final String band; // the rhythm the map shows, named in each sensor's words

  final String note; // the caption the screen shows under the picture (kept here for tests)
  final Key? paintKey; // the marks' CustomPaint, for tests (`Key('head')` on Live and Fit)
  final HeadView view;
  final List<SensorMark> marks;
  final bool labels;
  final bool hearing; // faint circles: roughly what each sensor hears (Live, from above)
  final bool lit; // the pulse is visible: the light pod's mark shows it
  // The brain map (022, constitution 1.3.0 II): one rhythm's share at each sensor's place, against
  // the person's own usual, drawn only at the sensor points; null shows contact instead.
  final Map<String, ActivityMark>? activity;
  final Color activityColour; // the rhythm's own colour, never a status colour

  @override
  Widget build(BuildContext context) {
    final spec = renderSpecs[view]!;
    return LayoutBuilder(builder: (context, box) {
      final side = math.min(box.maxWidth, box.maxHeight);
      return Center(
        child: SizedBox(
          width: box.maxWidth,
          height: side,
          child: Stack(children: [
            Center(
              child: SizedBox.square(
                dimension: side,
                child: Image.asset(spec.asset, key: Key('render-${view.name}'), fit: BoxFit.contain, filterQuality: FilterQuality.medium),
              ),
            ),
            Positioned.fill(
              child: CustomPaint(
                key: paintKey,
                painter: RenderMarksPainter(
                  spec: spec,
                  marks: marks,
                  labels: labels,
                  hearing: hearing,
                  lit: lit,
                  note: note,
                  activity: activity,
                  activityColour: activityColour,
                  band: band,
                  level: level,
                  repaint: repaint,
                ),
              ),
            ),
          ]),
        ),
      );
    });
  }
}

class RenderMarksPainter extends CustomPainter {
  RenderMarksPainter({
    required this.spec,
    required this.marks,
    required this.labels,
    required this.hearing,
    required this.lit,
    this.note = '',
    this.activity,
    this.activityColour = ink,
    this.band = '',
    this.level,
    super.repaint,
  });

  final double? Function(String sensor)? level;
  final Map<String, ActivityMark>? activity;
  final Color activityColour;
  final String band; // the rhythm the map shows, named in each label

  final RenderSpec spec;
  final List<SensorMark> marks;
  final String note;
  List<SensorMark> get sensors => marks; // the same name the drawn head used
  final bool labels;
  final bool hearing;
  final bool lit;

  @override
  void paint(Canvas canvas, Size size) {
    final side = math.min(size.width, size.height);
    final origin = Offset((size.width - side) / 2, (size.height - side) / 2);
    Offset at(Offset f) => origin + Offset(f.dx * side, f.dy * side);
    final dot = math.max(5.0, side * .016);

    final light = spec.light;
    if (light != null) {
      final c = at(light);
      canvas.drawPath(diamondPath(c, dot * .9), fill(lit ? scopeGreen : paper(.55)));
    }
    final map = activity;
    if (map != null) {
      _map(canvas, map, at, side, dot);
      return;
    }
    for (final m in marks) {
      final f = spec.sensors[m.name];
      if (f == null) continue; // not seen from this side
      final c = at(f);
      final live = level?.call(m.name);
      if (hearing) {
        canvas.drawCircle(c, side * .11, fill(paper(.035 + .07 * (live ?? 0))));
        dashedCircle(canvas, c, side * .11, stroke(paper(.22 + .25 * (live ?? 0)), 1));
      }
      if (live != null) {
        // the sensor's live glow: wider and brighter the more it picks up (a blink fills it)
        canvas.drawCircle(c, dot * (2 + 4.5 * live), Paint()..color = m.colour.withValues(alpha: .06 + .4 * live)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7));
      }
      canvas.drawCircle(c, dot * 2.1, fill(m.colour.withValues(alpha: .18)));
      canvas.drawCircle(c, dot * 1.25, fill(canvasDeep));
      canvas.drawCircle(c, dot, fill(m.colour));
      if (m.dashed) dashedCircle(canvas, c, dot * 2.4, stroke(m.colour.withValues(alpha: .8), 1.2));
      if (!labels) continue;
      final left = f.dx < .5;
      final reach = side * (spec.reach[m.name] ?? .085);
      final end = Offset(c.dx + (left ? -reach : reach), c.dy);
      canvas.drawLine(Offset(c.dx + (left ? -dot * 2.6 : dot * 2.6), c.dy), end, stroke(paper(.35), 1));
      final anchor = left ? Anchor.end : Anchor.start;
      final x = end.dx + (left ? -6 : 6);
      drawText(canvas, m.name, Offset(x, c.dy - 2), const TextStyle(fontFamily: mono, fontSize: 12.5, fontWeight: FontWeight.w500, color: ink), anchor: anchor);
      drawText(canvas, m.word, Offset(x, c.dy + 14), TextStyle(fontFamily: sans, fontSize: 11.5, color: m.colour), anchor: anchor);
    }
  }

  /// The brain map: at each sensor point a glow whose size follows the rhythm's share there, the
  /// share and the word against the person's usual beside it. Nothing between the points.
  void _map(Canvas canvas, Map<String, ActivityMark> map, Offset Function(Offset) at, double side, double dot) {
    // the head filled on one colour scale, estimated between the sensors (inverse-distance
    // weighting); a sensor without a clean reading or a usual pulls its area to grey, so nothing
    // borrows colour it was not measured to have (constitution 1.4.0, II)
    final scalp = spec.scalp;
    final known = <(Offset, double)>[];
    final unknown = <Offset>[];
    for (final MapEntry(key: name, value: f) in spec.sensors.entries) {
      final score = map[name]?.share == null ? null : map[name]?.score;
      if (score != null) {
        known.add((f, score));
      } else {
        unknown.add(f);
      }
    }
    canvas.save();
    if (scalp != null) {
      canvas.clipPath(Path()..addOval(Rect.fromPoints(at(scalp.topLeft), at(scalp.bottomRight))));
    }
    if (known.isNotEmpty) {
      const n = 44;
      final cell = side / n;
      final origin = at(Offset.zero);
      canvas.saveLayer(null, Paint()..imageFilter = ui.ImageFilter.blur(sigmaX: cell * 1.4, sigmaY: cell * 1.4));
      for (var i = 0; i < n; i++) {
        for (var j = 0; j < n; j++) {
          final p = Offset((i + .5) / n, (j + .5) / n);
          if (scalp != null && !_inOval(p, scalp.inflate(.03))) continue;
          var num = 0.0, den = 0.0, unk = 0.0;
          for (final (q, score) in known) {
            final w = _weight(p, q);
            num += w * score;
            den += w;
          }
          for (final q in unknown) {
            unk += _weight(p, q);
          }
          final colour = Color.lerp(mapColour(num / den), mapUsual, unk / (den + unk))!;
          canvas.drawRect(Rect.fromLTWH(origin.dx + i * cell, origin.dy + j * cell, cell + .8, cell + .8), fill(colour.withValues(alpha: .8)));
        }
      }
      canvas.restore();
    }
    canvas.restore();
    for (final MapEntry(key: name, value: f) in spec.sensors.entries) {
      final c = at(f);
      final a = map[name];
      final value = a?.share;
      if (value != null) {
        canvas.drawCircle(c, dot * .8, fill(ink));
      } else {
        dashedCircle(canvas, c, dot * 1.6, stroke(paper(.45), 1.1));
      }
      if (!labels) continue;
      final left = f.dx < .5;
      final reach = side * (spec.reach[name] ?? .085);
      final end = Offset(c.dx + (left ? -reach : reach), c.dy);
      final x = end.dx + (left ? -6 : 6);
      final anchor = left ? Anchor.end : Anchor.start;
      drawText(canvas, name, Offset(x, c.dy - 2), const TextStyle(fontFamily: mono, fontSize: 12.5, fontWeight: FontWeight.w500, color: ink), anchor: anchor);
      final colour = value == null ? caption : (a?.score == null ? inkSoft : mapColour(a!.score!));
      final style = TextStyle(fontFamily: sans, fontSize: 11.5, color: colour);
      if (value == null) {
        drawText(canvas, a?.why ?? 'no reading', Offset(x, c.dy + 14), style, anchor: anchor);
      } else {
        // two short lines so a label fits beside the head: the share, then the plain word
        drawText(canvas, '$band ${(value * 100).round()}%', Offset(x, c.dy + 14), style, anchor: anchor);
        drawText(canvas, mapWords(a?.word).replaceFirst('your usual', 'usual'), Offset(x, c.dy + 28), style, anchor: anchor);
      }
    }
  }

  static double _weight(Offset p, Offset q) => 1 / math.pow((p - q).distanceSquared + .004, 1.5);

  static bool _inOval(Offset p, Rect r) {
    final dx = (p.dx - r.center.dx) / (r.width / 2), dy = (p.dy - r.center.dy) / (r.height / 2);
    return dx * dx + dy * dy <= 1;
  }

  @override
  bool shouldRepaint(RenderMarksPainter old) => true;
}

/// One sensor on the brain map: its share of one rhythm (null without a clean reading), the word
/// against the person's usual ("above", "within", "below"), and why there is no number.
class ActivityMark {
  const ActivityMark({this.share, this.word, this.why, this.score});
  final double? share;
  final String? word;
  final String? why;
  final double? score; // where the share sits against the usual: 0 its middle, ±1 its edges
}

/// The words for a sensor on the map, plain enough to read without a legend.
String mapWords(String? word) => switch (word) {
      'above' => 'higher than your usual',
      'below' => 'lower than your usual',
      'within' => 'within your usual',
      _ => 'learning your usual',
    };

/// Where `value` sits against `range`: 0 the middle of the usual, ±1 its edges.
double? usualScore(double? value, (double, double)? range) {
  if (value == null || range == null) return null;
  final half = (range.$2 - range.$1) / 2;
  if (half <= 0) return null;
  return (value - (range.$1 + half)) / half;
}

/// The map's scale under the picture: lower, your usual, higher, in the map's colours.
class MapLegend extends StatelessWidget {
  const MapLegend({super.key});

  @override
  Widget build(BuildContext context) => Column(mainAxisSize: MainAxisSize.min, children: [
        SizedBox(
          width: 220,
          height: 8,
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(4),
              gradient: const LinearGradient(colors: [mapLower, mapUsual, mapHigher]),
            ),
          ),
        ),
        const SizedBox(height: 3),
        const SizedBox(
          width: 260,
          child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Text('lower', style: smallCaption),
            Text('your usual', style: smallCaption),
            Text('higher', style: smallCaption),
          ]),
        ),
      ]);
}

/// The view switch under the picture: Above, Front, Left, Back, Right.
class HeadViewSwitch extends StatelessWidget {
  const HeadViewSwitch({super.key, required this.view, required this.onView});
  final HeadView view;
  final ValueChanged<HeadView> onView;

  @override
  Widget build(BuildContext context) => Wrap(spacing: 6, alignment: WrapAlignment.center, children: [
        for (final v in HeadView.values)
          GestureDetector(
            key: Key('view-${v.name}'),
            onTap: () => onView(v),
            child: MouseRegion(
              cursor: SystemMouseCursors.click,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                decoration: BoxDecoration(
                  color: v == view ? paper(.10) : null,
                  border: Border.all(color: v == view ? paper(.22) : hairline),
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Text(renderSpecs[v]!.label, style: TextStyle(fontSize: 12, color: v == view ? ink : inkSoft)),
              ),
            ),
          ),
      ]);
}
