import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fonts.dart';

import 'package:mufuse_strip/src/now_card.dart';
import 'package:mufuse_strip/src/strip_state.dart';
import 'package:mufuse_strip/src/theme.dart';

Future<void> pumpCard(WidgetTester tester, StripState state) => tester.pumpWidget(
  MaterialApp(
    theme: stripTheme(),
    home: Material(
      color: canvas,
      child: SizedBox(width: 820, child: NowCard(state: state)),
    ),
  ),
);

void main() {
  setUpAll(loadFonts);

  const state = StripState(
    connected: true,
    sensors: {'AF7': 'good', 'AF8': 'good'},
    values: {'blinks_per_min': 31.0, 'hr_bpm': 64.2, 'alpha_above': 0.301},
    z: {'blinks_per_min': 2.4, 'hr_bpm': 0.2, 'alpha_above': -0.4, 'rmssd_ms': null},
    words: {'blinks_per_min': 'higher', 'hr_bpm': 'steady', 'alpha_above': 'usual', 'rmssd_ms': null},
    moments: [Moment(MomentKind.shift, 10, series: 'blinks_per_min')],
  );

  testWidgets('each measure shows the engine word and its value', (tester) async {
    await pumpCard(tester, state);
    expect(find.text('Blink rate'), findsOneWidget);
    expect(find.text('higher'), findsOneWidget);
    expect(find.text('31 /min'), findsOneWidget);
    expect(find.text('steady'), findsOneWidget);
    expect(find.text('64 bpm'), findsOneWidget);
    expect(find.text('2.0×'), findsOneWidget); // 039: alpha above the background slope
    expect(find.text('2 of 2 forehead sensors good'), findsOneWidget);
  });

  testWidgets('a measure without a baseline says learning and has no dot', (tester) async {
    await pumpCard(tester, state);
    expect(find.text('learning'), findsWidgets);
    expect(find.byKey(const Key('pt:rmssd_ms')), findsNothing);
    expect(find.byKey(const Key('pt:hr_bpm')), findsOneWidget);
  });

  testWidgets('only a measure in an open shift is amber', (tester) async {
    await pumpCard(tester, state);
    Color colourOf(String series) => (tester.widget<Container>(find.byKey(Key('pt:$series'))).decoration! as BoxDecoration).color!;
    expect(colourOf('blinks_per_min'), accent);
    expect(colourOf('hr_bpm'), ink);
  });

  testWidgets('the dot is drawn whole, not clipped by its scale', (tester) async {
    await pumpCard(tester, state);
    final scale = tester.getRect(find.byKey(const Key('scale:hr_bpm')));
    final dot = tester.getRect(find.byKey(const Key('pt:hr_bpm')));
    expect(dot.size, const Size(10, 10));
    expect(scale.top, lessThanOrEqualTo(dot.top));
    expect(scale.bottom, greaterThanOrEqualTo(dot.bottom));
  });

  testWidgets('the dot sits on a ±3 scale around the baseline', (tester) async {
    await pumpCard(tester, state);
    expect(dotShare(0), 0.5);
    expect(dotShare(3), 1.0);
    expect(dotShare(-9), 0.0); // kept on the scale
    expect(dotShare(1.5), 0.75);
  });

  testWidgets('a dot past the end of the scale is drawn whole, at the end', (tester) async {
    await pumpCard(tester, state.copyWith(z: {...state.z, 'blinks_per_min': 5.0}));
    final scale = tester.getRect(find.byKey(const Key('scale:blinks_per_min')));
    final dot = tester.getRect(find.byKey(const Key('pt:blinks_per_min')));
    expect(dot.right, lessThanOrEqualTo(scale.right));
    expect(dot.right, greaterThan(scale.right - 12));
  });

  testWidgets('the scale names its ends, and a measure still learning shows its value', (tester) async {
    await pumpCard(tester, state.copyWith(values: {...state.values, 'exponent': 1.21}));
    expect(find.text('below'), findsOneWidget);
    expect(find.text('above'), findsOneWidget);
    expect(find.text('1.21'), findsOneWidget);
    expect(find.text('learning baseline'), findsOneWidget);
    expect(find.byKey(const Key('pt:exponent')), findsNothing);
  });

  testWidgets('the beat-to-beat swing is not on the card: it is compared with nothing (039)', (tester) async {
    await pumpCard(tester, state.copyWith(values: {...state.values, 'rmssd_ms': 31.0}));
    expect(find.text('HRV'), findsNothing);
    expect(find.text('31 ms'), findsNothing);
    expect(rows.map((r) => r.$1), isNot(contains('rmssd_ms')));
  });

  testWidgets('on a wide strip the scale keeps a readable width', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: stripTheme(),
        home: Material(
          color: canvas,
          child: SizedBox(width: 1500, child: NowCard(state: state)),
        ),
      ),
    );
    expect(tester.getSize(find.byKey(const Key('scale:hr_bpm'))).width, lessThanOrEqualTo(360));
  });
}
