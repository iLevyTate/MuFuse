import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'fonts.dart';
import 'package:mufuse_strip/src/now_card.dart';
import 'package:mufuse_strip/src/strip_state.dart';
import 'package:mufuse_strip/src/theme.dart';

Future<void> pumpCard(WidgetTester tester, StripState state) => tester.pumpWidget(MaterialApp(
      theme: stripTheme(),
      home: Material(color: canvas, child: SizedBox(width: 820, child: NowCard(state: state))),
    ));

void main() {
  setUpAll(loadFonts);

  const state = StripState(
    connected: true,
    sensors: {'AF7': 'good', 'AF8': 'good'},
    values: {'blinks_per_min': 31.0, 'hr_bpm': 64.2, 'alpha_share': 0.389},
    z: {'blinks_per_min': 2.4, 'hr_bpm': 0.2, 'alpha_share': -0.4, 'rmssd_ms': null},
    words: {'blinks_per_min': 'higher', 'hr_bpm': 'steady', 'alpha_share': 'usual', 'rmssd_ms': null},
    moments: [Moment(MomentKind.shift, 10, series: 'blinks_per_min')],
  );

  testWidgets('each measure shows the engine word and its value', (tester) async {
    await pumpCard(tester, state);
    expect(find.text('Blink rate'), findsOneWidget);
    expect(find.text('higher'), findsOneWidget);
    expect(find.text('31 /min'), findsOneWidget);
    expect(find.text('steady'), findsOneWidget);
    expect(find.text('64 bpm'), findsOneWidget);
    expect(find.text('39%'), findsOneWidget); // alpha share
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
    Color colourOf(String series) =>
        (tester.widget<Container>(find.byKey(Key('pt:$series'))).decoration! as BoxDecoration).color!;
    expect(colourOf('blinks_per_min'), phosphorAmber);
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
}
