// 022: the brain map on Live (constitution 1.3.0, II): one rhythm's share at each sensor point,
// against your usual, never painted between the points, never in a status colour.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mufuse_strip/src/monitor_live.dart';
import 'package:mufuse_strip/src/monitor_parts.dart';
import 'package:mufuse_strip/src/monitor_renders.dart';
import 'package:mufuse_strip/src/monitor_state.dart';
import 'package:mufuse_strip/src/monitor_view.dart';
import 'package:mufuse_strip/src/strip_view.dart';
import 'package:mufuse_strip/src/theme.dart';

import 'fonts.dart';
import 'monitor_fixture.dart';

Future<void> _live(WidgetTester tester, MonitorState state) async {
  tester.view.physicalSize = const Size(1280, 830);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(
    theme: stripTheme(),
    home: MonitorView(state: state, engineRunning: true, tab: MonitorTab.live, onMark: (_) async => null),
  ));
  await tester.pump();
}

RenderMarksPainter _painter(WidgetTester tester) =>
    tester.widget<CustomPaint>(find.byKey(const Key('head'))).painter! as RenderMarksPainter;

void main() {
  setUpAll(loadFonts);

  test('each forehead sensor gets its share and its word against the usual', () {
    final state = replayedState();
    final map = activityOf(state, 'alpha');
    expect(map.keys, ['AF7', 'AF8', 'TP9', 'TP10']);
    for (final s in ['AF7', 'AF8']) {
      expect(map[s]!.share, isNotNull);
      expect(map[s]!.share!, inInclusiveRange(0.0, 1.0));
      expect(['above', 'within', 'below'], contains(map[s]!.word));
    }
  });

  test('an ear without clean seconds has no number and says why', () {
    final state = replayedState();
    final ear = activityOf(state, 'alpha')['TP10']!;
    if (ear.share == null) expect(ear.why, 'not clean right now');
  });

  testWidgets('Contact is the default; Map draws the rhythm at the sensor points', (tester) async {
    await _live(tester, replayedState());
    expect(_painter(tester).activity, isNull);
    await tester.tap(find.descendant(of: find.byKey(const Key('map-switch')), matching: find.text('Map')));
    await tester.pump();
    final p = _painter(tester);
    expect(p.activity, isNotNull);
    expect(p.activityColour, bandColours['alpha']);
    expect(tester.widget<Text>(find.byKey(const Key('head-note'))).data, mapNote);
    expect(mapNote, contains('4 sensors'));
    expect(mapNote, contains('not measured'));
    expect(find.byKey(const Key('map-legend')), findsOneWidget);
    await tester.tap(find.descendant(of: find.byKey(const Key('map-band')), matching: find.text('Theta')));
    await tester.pump();
    expect(_painter(tester).activityColour, bandColours['theta']);
  });

  test('the map uses its own scale, never the status colours', () {
    for (final score in [-3.0, -1.0, 0.0, 1.0, 3.0]) {
      expect([scopeGreen, fairAmber, clipRed], isNot(contains(mapColour(score))));
    }
    expect(mapColour(0), mapUsual);
    expect(mapColour(-9), mapLower);
    expect(mapColour(9), mapHigher);
  });

  test('a sensor reads in plain words, and its place against the usual is a score', () {
    expect(mapWords('above'), 'higher than your usual');
    expect(mapWords('below'), 'lower than your usual');
    expect(mapWords('within'), 'within your usual');
    expect(mapWords(null), 'learning your usual');
    expect(usualScore(.25, (.2, .3)), closeTo(0, 1e-9)); // the middle of the usual
    expect(usualScore(.3, (.2, .3)), closeTo(1, 1e-9)); // its upper edge
    expect(usualScore(.4, (.2, .3)), closeTo(3, 1e-9)); // well above
    expect(usualScore(.4, null), isNull);
  });
}
