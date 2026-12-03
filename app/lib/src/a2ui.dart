// A2UI v1.0 cards (034, https://a2ui.org): the engine sends small cards as A2UI messages and the
// strip draws them natively. Only what MuFuse's cards use is drawn: Card, Column, Row, Text, Button
// and Divider from the basic catalog, and Trend from MuFuse's own; anything else is left out.
// Values may be bound to the card's data model with {"@path": "/a/b"}. A button sends an A2UI
// `action` (name, surfaceId, sourceComponentId, timestamp, context) back to the engine.

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'a2ui_model.dart';

export 'a2ui_model.dart';
import 'monitor_paint.dart';
import 'theme.dart';

/// A card, drawn from its "root".
class A2uiCard extends StatelessWidget {
  const A2uiCard({super.key, required this.card, required this.onAction});
  final A2uiSurface card;
  final void Function(Map<String, dynamic> action) onAction;

  @override
  Widget build(BuildContext context) => _build('root', 0);

  Widget _build(String id, int depth) {
    final c = card.components[id];
    if (c == null || depth > 12) return const SizedBox.shrink();
    Widget child(String key) => _build('${c[key]}', depth + 1);
    List<Widget> children() => [for (final k in (c['children'] as List? ?? const [])) _build('$k', depth + 1)];
    String text(String key) => '${resolveValue(c[key], card.data) ?? ''}';
    switch (c['component']) {
      case 'Card':
        return Container(
          key: Key('a2ui-$id'),
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
          decoration: BoxDecoration(color: surfaceRaised, borderRadius: BorderRadius.circular(14), border: Border.all(color: paper(.06))),
          child: child('child'),
        );
      case 'Column':
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (final (i, w) in children().indexed) ...[if (i > 0) const SizedBox(height: 7), w],
        ]);
      case 'Row':
        final kids = [for (final k in (c['children'] as List? ?? const [])) '$k'];
        return Row(children: [
          for (final (i, k) in kids.indexed) ...[
            if (i > 0) const SizedBox(width: 10),
            _weighted(k, _build(k, depth + 1)),
          ],
        ]);
      case 'Text':
        final t = text('text');
        if (t.startsWith('#')) {
          return Text(t.replaceFirst(RegExp(r'^#+\s*'), ''), key: Key('a2ui-$id'), style: const TextStyle(fontFamily: mono, fontSize: 11, letterSpacing: 1.2, color: caption));
        }
        final small = c['variant'] == 'caption';
        return Text(t, key: Key('a2ui-$id'), maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: small ? 12 : 13.5, color: small ? inkSoft : ink));
      case 'Divider':
        return Container(height: 1, color: hairline);
      case 'Button':
        final primary = c['variant'] == 'primary';
        return TextButton(
          key: Key('a2ui-$id'),
          onPressed: () => _press(id, c),
          style: TextButton.styleFrom(
            foregroundColor: primary ? canvasDeep : inkSoft,
            backgroundColor: primary ? accent : paper(.05),
            shape: const StadiumBorder(),
            padding: const EdgeInsets.symmetric(horizontal: 12),
            minimumSize: const Size(0, 30),
            textStyle: const TextStyle(fontFamily: sans, fontSize: 12.5),
          ),
          child: DefaultTextStyle.merge(style: TextStyle(color: primary ? canvasDeep : inkSoft), child: child('child')),
        );
      case 'Trend':
        double? number(String key) => (resolveValue(c[key], card.data) as num?)?.toDouble();
        final points = [for (final p in (c['points'] as List? ?? const [])) (p as num?)?.toDouble()];
        return SizedBox(
          key: Key('a2ui-$id'),
          height: 32,
          child: CustomPaint(painter: TrendPainter(points, number('low'), number('high'), _tones[c['tone']] ?? inkSoft)),
        );
      default:
        return const SizedBox.shrink(); // a component this strip does not draw
    }
  }

  Widget _weighted(String id, Widget w) {
    final weight = card.components[id]?['weight'];
    return weight is num ? Expanded(flex: weight.round().clamp(1, 12), child: w) : w;
  }

  void _press(String id, Map<String, dynamic> c) {
    final action = c['action'];
    final event = action is Map ? action['event'] : null;
    if (event is! Map || event['name'] == null) return;
    final context = event['context'] is Map ? Map<String, dynamic>.from(event['context'] as Map) : <String, dynamic>{};
    onAction({
      'name': '${event['name']}',
      'surfaceId': card.id,
      'sourceComponentId': id,
      'timestamp': DateTime.now().toUtc().toIso8601String(),
      'context': {for (final e in context.entries) e.key: resolveValue(e.value, card.data)},
    });
  }
}

const _tones = {'alpha': alphaColour, 'theta': thetaColour, 'beta': betaColour, 'heart': inkBody};

/// A measure's last minutes (044): a line, older faint and the newest bright, over the usual range
/// as a soft band, ending on a dot for the value the answer was written from. A gap (null) breaks
/// the line. No track and no handle: the old bar with a dot read as a slider to drag.
class TrendPainter extends CustomPainter {
  TrendPainter(this.points, this.low, this.high, this.tone);
  final List<double?> points;
  final double? low, high;
  final Color tone;

  @override
  void paint(Canvas canvas, Size size) {
    final known = [for (final p in points) ?p, ?low, ?high];
    if (known.isEmpty) return;
    var lo = known.reduce(math.min), hi = known.reduce(math.max);
    final pad = math.max((hi - lo) * .18, hi.abs() * .02 + 1e-9);
    lo -= pad;
    hi += pad;
    const inset = 4.0; // room for the dot at either end
    double y(double v) => inset + (1 - (v - lo) / (hi - lo)) * (size.height - 2 * inset);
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
      !listEquals(old.points, points) || old.low != low || old.high != high || old.tone != tone;
}
