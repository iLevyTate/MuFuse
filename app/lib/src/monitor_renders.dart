// The headband on a head, rendered (020): the owner's Blender renders as the picture, and each
// sensor's live state drawn on top where it really sits. The pictures carry no colours of their
// own, so they can never disagree with the signal. Positions are fractions of the square render,
// measured on the renders with status dots (`mufuse-blender-renders/with-status`).

import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'monitor_head.dart';
import 'monitor_paint.dart';
import 'theme.dart';

enum HeadView { top, front, left, back, right }

class RenderSpec {
  const RenderSpec(this.asset, this.label, this.sensors, {this.light, this.reach = const {}});
  final String asset;
  final String label; // the view's name, for the switch under the picture
  final Map<String, Offset> sensors; // sensor -> where it sits, as fractions of the render
  final Offset? light; // the light sensors' pod, when the view shows it
  final Map<String, double> reach; // a longer leader, as a fraction, where a label would sit on the strap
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
    this.paintKey,
  });

  final String note; // the caption the screen shows under the picture (kept here for tests)
  final Key? paintKey; // the marks' CustomPaint, for tests (`Key('head')` on Live and Fit)
  final HeadView view;
  final List<SensorMark> marks;
  final bool labels;
  final bool hearing; // faint circles: roughly what each sensor hears (Live, from above)
  final bool lit; // the pulse is visible: the light pod's mark shows it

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
                painter: RenderMarksPainter(spec: spec, marks: marks, labels: labels, hearing: hearing, lit: lit, note: note),
              ),
            ),
          ]),
        ),
      );
    });
  }
}

class RenderMarksPainter extends CustomPainter {
  RenderMarksPainter({required this.spec, required this.marks, required this.labels, required this.hearing, required this.lit, this.note = ''});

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
    for (final m in marks) {
      final f = spec.sensors[m.name];
      if (f == null) continue; // not seen from this side
      final c = at(f);
      if (hearing) {
        canvas.drawCircle(c, side * .11, fill(paper(.035)));
        dashedCircle(canvas, c, side * .11, stroke(paper(.22), 1));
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

  @override
  bool shouldRepaint(RenderMarksPainter old) => true;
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
