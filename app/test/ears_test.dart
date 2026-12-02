// The ears on screen (018 part b): an ear sensor is drawn solid and says "reading" in the seconds
// the engine counts it, and dashed with "not clean yet" while it touches but is not counted; Live
// shows the ears' rhythms beside the forehead's on a switch; Fit's checklist says whether each ear
// is reading; Try it's eyes closed vs open shows the ears' alpha when they read clean.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mufuse_strip/src/monitor_charts.dart';
import 'package:mufuse_strip/src/monitor_head.dart';
import 'package:mufuse_strip/src/monitor_renders.dart';
import 'package:mufuse_strip/src/monitor_live.dart';
import 'package:mufuse_strip/src/monitor_parts.dart';
import 'package:mufuse_strip/src/monitor_try.dart';
import 'package:mufuse_strip/src/monitor_view.dart';
import 'package:mufuse_strip/src/theme.dart';

import 'fonts.dart';
import 'monitor_fixture.dart';
import 'monitor_rig.dart';

const allGood = {'AF7': 'good', 'AF8': 'good', 'TP9': 'good', 'TP10': 'good'};

Map<String, SensorMark> marks(WidgetTester tester) => {
      for (final m in (tester.widget<CustomPaint>(find.byKey(const Key('head'))).painter! as RenderMarksPainter).sensors) m.name: m,
    };

String word(WidgetTester tester, String sensor) => tester.widget<Text>(find.byKey(Key('word-$sensor'))).data!;

Future<void> pick(WidgetTester tester, Key switchKey, String label) async {
  await tester.tap(find.descendant(of: find.byKey(switchKey), matching: find.text(label)));
  await tester.pump();
}

void main() {
  setUpAll(loadFonts);

  testWidgets('Live: a counted ear is solid and reading; touching but not counted, dashed and not clean yet', (tester) async {
    final rig = Rig(replayedState()); // TP9 touching and counted, TP10 settling
    await rig.pump(tester);
    var m = marks(tester);
    expect((m['TP9']!.dashed, m['TP9']!.word, m['TP9']!.colour), (false, 'reading', scopeGreen));
    expect((m['TP10']!.dashed, m['TP10']!.word), (true, 'settling'));
    expect((m['AF7']!.dashed, m['AF7']!.word), (false, 'reading'));
    expect(word(tester, 'TP9'), 'reading');
    // the next second TP9 still touches, but the engine does not count it (a clenched jaw, say)
    await rig.second(tester, now + 1);
    m = marks(tester);
    expect((m['TP9']!.dashed, m['TP9']!.word, m['TP9']!.colour), (true, 'not clean yet', fairAmber));
    expect(word(tester, 'TP9'), 'not clean yet');
    expect(find.text('raw only'), findsNothing);
    expect((tester.widget<CustomPaint>(find.byKey(const Key('head'))).painter! as RenderMarksPainter).note, headNote);
  });

  testWidgets('Brain rhythms: the forehead first; behind the ears on the switch, against their own usual', (tester) async {
    final rig = Rig(replayedState());
    await rig.pump(tester);
    expect(find.byKey(const Key('band-alpha')), findsOneWidget);
    expect(find.byKey(const Key('ears-band-alpha')), findsNothing);
    await pick(tester, const Key('rhythms-sensors'), 'Behind the ears');
    for (final band in ['theta', 'alpha', 'beta']) {
      expect(find.byKey(Key('ears-band-$band')), findsOneWidget);
    }
    expect(find.byKey(const Key('band-delta')), findsNothing); // the ears send theta, alpha and beta only
    expect(tester.widget<Text>(find.byKey(const Key('ears-band-alpha'))).data, 'above usual');
    expect(find.byKey(const Key('usual-band')), findsNWidgets(3));
    expect(tester.widget<Text>(find.byKey(const Key('ears-caption'))).data, startsWith('Behind the ears · from 90% of the last 30 s'));
    // ten seconds without a clean ear: one faint line, nothing made up
    for (var k = 1; k <= 10; k++) {
      await rig.second(tester, now + k);
    }
    expect(find.text(earsNotCleanText), findsOneWidget);
    expect(find.byKey(const Key('ears-band-alpha')), findsNothing);
    await pick(tester, const Key('rhythms-sensors'), 'Forehead');
    expect(find.byKey(const Key('band-alpha')), findsOneWidget);
  });

  testWidgets("Signals: the rhythm lines switch to the ears' seconds and their usual", (tester) async {
    final rig = Rig(replayedState());
    await rig.pump(tester, live: LiveView.signals);
    List<SparkPainter> sparks() =>
        [for (final c in tester.widgetList<CustomPaint>(find.byType(CustomPaint))) if (c.painter is SparkPainter) c.painter! as SparkPainter];
    expect(sparks().map((p) => p.value), everyElement(isNull));
    await pick(tester, const Key('lines-sensors'), 'Behind the ears');
    final ears = sparks();
    expect(ears, hasLength(3));
    expect(ears.map((p) => p.value), everyElement(isNotNull));
    expect(ears.firstWhere((p) => p.band == 'alpha').usual, (0.32, 0.4));
    expect(tester.takeException(), isNull);
  });

  testWidgets('Fit: each ear says whether it is reading, in the drawing and the checklist', (tester) async {
    final rig = Rig(replayedState(contact: allGood));
    await rig.pump(tester, tab: MonitorTab.fit);
    final m = marks(tester);
    expect((m['TP9']!.dashed, m['TP9']!.word), (false, 'reading · behind the ear'));
    expect((m['TP10']!.dashed, m['TP10']!.word), (false, 'reading · behind the ear'));
    for (final ear in ['TP9', 'TP10']) {
      expect(find.descendant(of: find.byKey(Key('fit-$ear')), matching: find.textContaining('reading clean', findRichText: true)), findsOneWidget);
      expect(find.byKey(Key('clean-$ear')), findsOneWidget);
    }
    expect(find.textContaining('not counted', findRichText: true), findsNothing);
    // touching, but not clean this second
    await rig.second(tester, now + 1, contact: allGood);
    expect(marks(tester)['TP9']!.word, 'not clean yet · behind the ear');
    expect(find.descendant(of: find.byKey(const Key('fit-TP9')), matching: find.textContaining('reading not clean yet', findRichText: true)), findsOneWidget);
    expect(find.text('Relax your jaw and hold still'), findsNWidgets(2));
    expect(find.byKey(const Key('clean-TP9')), findsNothing);
  });

  testWidgets("Try it: the eyes' rounds show the ears beside the forehead when they read clean", (tester) async {
    final rig = Rig(replayedState());
    await rig.pump(tester, tab: MonitorTab.fit, fit: FitView.check);
    expect(find.text(eyesSmall), findsOneWidget);
    expect(eyesSmall, contains('Behind the ears'));
    await tester.tap(find.byKey(const Key('guess-rise')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('try-start')));
    await tester.pump();
    for (var k = 1; k <= 120; k++) {
      await rig.second(tester, now + k, alpha: eyesAlpha(k), earsAlpha: earsEyesAlpha(k));
      if (k == 60) {
        // while it runs only the forehead's bars are drawn
        expect((tester.widget<CustomPaint>(find.byKey(const Key('rounds'))).painter! as RoundsPainter).withEars, isFalse);
      }
    }
    final painter = tester.widget<CustomPaint>(find.byKey(const Key('rounds'))).painter! as RoundsPainter;
    expect(painter.withEars, isTrue);
    expect(
      tester.widget<Text>(find.byKey(const Key('eyes-summary'))).data,
      'At the forehead alpha share was higher with eyes closed in 2 of 2 rounds with a reading; '
      'behind the ears, in 2 of 2 rounds with a reading.',
    );
    expect(find.byKey(const Key('eyes-common')), findsNothing);
  });

  testWidgets('Try it: without a clean ear the result is the forehead alone, as before', (tester) async {
    final rig = Rig(replayedState());
    await rig.pump(tester, tab: MonitorTab.fit, fit: FitView.check);
    await tester.tap(find.byKey(const Key('guess-rise')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('try-start')));
    await tester.pump();
    for (var k = 1; k <= 120; k++) {
      await rig.second(tester, now + k, alpha: eyesAlpha(k));
    }
    expect((tester.widget<CustomPaint>(find.byKey(const Key('rounds'))).painter! as RoundsPainter).withEars, isFalse);
    expect(tester.widget<Text>(find.byKey(const Key('eyes-summary'))).data, 'Alpha share was higher with eyes closed in 2 of 2 rounds with a reading.');
  });
}
