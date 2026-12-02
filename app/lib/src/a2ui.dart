// A2UI v1.0 cards (034, https://a2ui.org): the engine sends small cards as A2UI messages and the
// strip draws them natively. Only what MuFuse's cards use is drawn: Card, Column, Row, Text, Button
// and Divider from the basic catalog, and UsualBar from MuFuse's own; anything else is left out.
// Values may be bound to the card's data model with {"@path": "/a/b"}. A button sends an A2UI
// `action` (name, surfaceId, sourceComponentId, timestamp, context) back to the engine.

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
      case 'UsualBar':
        double number(String key) => (resolveValue(c[key], card.data) as num?)?.toDouble() ?? 0;
        return SizedBox(
          key: Key('a2ui-$id'),
          height: 10,
          child: CustomPaint(painter: _UsualBarPainter(number('value'), number('low'), number('high'))),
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

/// A value against its usual range: the range a soft band, the value a dot on the track.
class _UsualBarPainter extends CustomPainter {
  _UsualBarPainter(this.value, this.low, this.high);
  final double value, low, high;

  @override
  void paint(Canvas canvas, Size size) {
    final span = (high - low).abs();
    final lo = low - span * 1.2, hi = high + span * 1.2; // the usual sits in the middle third
    double x(double v) => ((v - lo) / (hi - lo)).clamp(0.0, 1.0) * size.width;
    final y = size.height / 2;
    canvas.drawRRect(RRect.fromLTRBR(0, y - 1.5, size.width, y + 1.5, const Radius.circular(2)), Paint()..color = paper(.08));
    canvas.drawRRect(RRect.fromLTRBR(x(low), y - 4, x(high), y + 4, const Radius.circular(4)), Paint()..color = paper(.16));
    canvas.drawCircle(Offset(x(value), y), 4.5, Paint()..color = ink);
  }

  @override
  bool shouldRepaint(_UsualBarPainter old) => old.value != value || old.low != low || old.high != high;
}
