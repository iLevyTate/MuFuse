import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fonts.dart';

import 'package:mufuse_strip/src/now_card.dart';
import 'package:mufuse_strip/src/trend_line.dart';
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

  // 046: a line of the last minutes, like the chat's card, not a dot on a track (it read as a slider)
  TrendPainter line(WidgetTester tester, String series) => tester
      .widget<CustomPaint>(find.descendant(of: find.byKey(Key('scale:$series')), matching: find.byType(CustomPaint)))
      .painter! as TrendPainter;

  testWidgets('a measure without a baseline says learning and draws no line', (tester) async {
    await pumpCard(tester, state.copyWith(values: {...state.values, 'exponent': 1.21}));
    expect(find.text('1.21'), findsOneWidget);
    expect(find.text('learning baseline'), findsOneWidget);
    expect(line(tester, 'exponent').points.whereType<double>(), isEmpty);
  });

  testWidgets('each measure is a line of its last minutes around the half-hour baseline, ending now', (tester) async {
    await pumpCard(tester, state.copyWith(zTrail: {'hr_bpm': [0.5, null, -0.1, 0.2]}));
    final hr = line(tester, 'hr_bpm');
    expect(hr.points, [0.5, null, -0.1, 0.2]); // the last point is the z shown now
    await pumpCard(tester, state); // before any trail: the z now, alone
    expect(line(tester, 'hr_bpm').points, [0.2]);
    expect((hr.low, hr.high), (-1.0, 1.0)); // the band: about the same as the last half hour
    expect((hr.floor, hr.ceiling), (-3.0, 3.0)); // every row on one ±3 scale
    expect(find.byKey(const Key('pt:hr_bpm')), findsNothing); // no handle
  });

  testWidgets('only a measure in an open shift is drawn in the accent colour', (tester) async {
    await pumpCard(tester, state);
    expect(line(tester, 'blinks_per_min').tone, accent);
    expect(line(tester, 'hr_bpm').tone, isNot(accent));
    expect(line(tester, 'alpha_above').tone, alphaColour);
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
