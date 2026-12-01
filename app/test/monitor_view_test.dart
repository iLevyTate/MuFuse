import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mufuse_strip/src/first_run.dart';
import 'package:mufuse_strip/src/monitor_controller.dart';
import 'package:mufuse_strip/src/monitor_renders.dart';
import 'package:mufuse_strip/src/monitor_live.dart';
import 'package:mufuse_strip/src/monitor_parts.dart';
import 'package:mufuse_strip/src/monitor_state.dart';
import 'package:mufuse_strip/src/monitor_view.dart';
import 'package:mufuse_strip/src/theme.dart';

import 'examples.dart';
import 'fonts.dart';
import 'monitor_fixture.dart';

const sizes = [Size(1280, 830), Size(1024, 768)];

class Pressed {
  final marks = <String>[];
  var lookback = 0, previous = 0, next = 0;
}

Future<Pressed> pumpMonitor(
  WidgetTester tester,
  MonitorState state, {
  Size size = const Size(1280, 830),
  MonitorTab tab = MonitorTab.live,
  LiveView live = LiveView.overview,
  bool engineRunning = true,
  bool hasPrevious = false,
  LookbackView lookback = LookbackView.day,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final pressed = Pressed();
  await tester.pumpWidget(MaterialApp(
    theme: stripTheme(),
    home: MonitorView(
      state: state,
      engineRunning: engineRunning,
      tab: tab,
      live: live,
      lookback: lookback,
      onMark: (label) async {
        pressed.marks.add(label);
        return null;
      },
      onOpenLookback: () => pressed.lookback++,
      onPrevious: () => pressed.previous++,
      onNext: () => pressed.next++,
      hasPrevious: hasPrevious,
    ),
  ));
  await tester.pump();
  return pressed;
}

RenderMarksPainter head(WidgetTester tester) =>
    tester.widget<CustomPaint>(find.byKey(const Key('head'))).painter! as RenderMarksPainter;

MonitorState withShown(MonitorState s, Map<String, dynamic> lookback) => s.copyWith(shown: () => Lookback.of(lookback));

void main() {
  setUpAll(loadFonts);

  group('no overflow at 1280 x 830 and 1024 x 768', () {
    for (final size in sizes) {
      for (final (tab, live) in [
        (MonitorTab.live, LiveView.overview),
        (MonitorTab.live, LiveView.signals),
        (MonitorTab.fit, LiveView.overview),
        (MonitorTab.lookBack, LiveView.overview),
        (MonitorTab.learn, LiveView.overview),
      ]) {
        testWidgets('${tab.name} ${tab == MonitorTab.live ? live.name : ''} at ${size.width.toInt()}', (tester) async {
          final state = withShown(replayedState(), lookbackOf());
          await pumpMonitor(tester, state, size: size, tab: tab, live: live);
          expect(tester.takeException(), isNull);
          // and while learning the usual range, with the first seconds only
          await pumpMonitor(tester, withShown(replayedState(usual: false, sessions: 2), lookbackOf(usual: false)), size: size, tab: tab, live: live);
          expect(tester.takeException(), isNull);
          await pumpMonitor(tester, const MonitorState(), size: size, tab: tab, live: live, engineRunning: false);
          expect(tester.takeException(), isNull);
        });
      }
    }
  });

  testWidgets('Overview: an ear reads when the engine counts it, delta and gamma faded with their reasons', (tester) async {
    await pumpMonitor(tester, replayedState());
    expect(tester.widget<Text>(find.byKey(const Key('word-TP9'))).data, 'reading'); // TP9 clean and counted (018)
    expect(tester.widget<Text>(find.byKey(const Key('word-TP10'))).data, 'settling'); // TP10 is settling
    expect(find.text('mostly eye movement here'), findsOneWidget);
    expect(find.text('mostly muscle here'), findsOneWidget);
    expect(find.textContaining('2–4 Hz', findRichText: true), findsOneWidget);
    expect(find.textContaining('30–40 Hz', findRichText: true), findsOneWidget);
    expect(find.byKey(const Key('usual-band')), findsNWidgets(3)); // theta, alpha, beta only
    expect(tester.widget<Text>(find.byKey(const Key('band-alpha'))).data, 'above usual');
    expect(find.text('Forehead reading'), findsOneWidget);
    expect(find.text('Recording · private'), findsOneWidget);
  });

  testWidgets('an ear wears a dashed ring while it does not read clean; the forehead sensors never do', (tester) async {
    await pumpMonitor(tester, replayedState());
    final marks = {for (final m in head(tester).sensors) m.name: m};
    expect(marks['TP9']!.dashed, isFalse); // counted this second (018)
    expect(marks['TP10']!.dashed, isTrue);
    expect(marks['AF7']!.dashed, isFalse);
    expect(marks['AF8']!.dashed, isFalse);
    expect(marks['AF7']!.colour, scopeGreen); // colours grade the signal
    expect(marks['TP10']!.colour, fairAmber);
  });

  testWidgets('the headline describes the signal against the usual range, never the person', (tester) async {
    await pumpMonitor(tester, replayedState());
    final headline = tester.widget<Text>(find.byKey(const Key('headline'))).textSpan!.toPlainText();
    expect(headline, startsWith('Alpha share is above your usual range'));
    for (final word in ['calm', 'focused', 'stressed', 'anxious', 'score']) {
      expect(headline.toLowerCase(), isNot(contains(word)));
    }
  });

  testWidgets('while the usual range is learnt, the window says so and compares nothing', (tester) async {
    await pumpMonitor(tester, replayedState(usual: false, sessions: 2));
    expect(find.text('Learning your usual · session 3 of 7'), findsOneWidget); // the rhythms card
    expect(find.byKey(const Key('usual-band')), findsNothing);
    expect(find.text('above usual'), findsNothing);
    expect(find.text('learning your usual'), findsNWidgets(3));
  });

  testWidgets('the marks are on every live view and send their labels', (tester) async {
    for (final live in LiveView.values) {
      final pressed = await pumpMonitor(tester, replayedState(), live: live);
      await tester.tap(find.text('Mark this moment'));
      await tester.pump();
      await tester.tap(find.text("Doesn't match how I feel"));
      await tester.pump();
      expect(pressed.marks, ['moment', mismatch]);
      await tester.pump(const Duration(seconds: 2));
    }
  });

  testWidgets('the Overview | Signals switch changes the view', (tester) async {
    await pumpMonitor(tester, replayedState());
    expect(find.byKey(const Key('two-minutes')), findsOneWidget);
    await tester.tap(find.text('Signals'));
    await tester.pump();
    expect(find.byKey(const Key('forehead')), findsOneWidget);
    expect(find.byKey(const Key('two-minutes')), findsNothing);
  });

  testWidgets('Signals: heart rate, blood oxygen live and Experimental, what alpha share is', (tester) async {
    await pumpMonitor(tester, replayedState(), live: LiveView.signals);
    expect(tester.widget<Text>(find.byKey(const Key('bpm'))).data, isNotEmpty);
    expect(find.byKey(const Key('oxygen-trace')), findsOneWidget);
    expect(find.text(BloodOxygenCard.caveat), findsOneWidget); // how far to trust it, beside it
    expect(find.text('Experimental'), findsWidgets);
    expect(find.text("WHAT YOU'RE SEEING · ALPHA SHARE"), findsOneWidget);
    expect(find.textContaining('Alpha is the part of the forehead signal', findRichText: true), findsOneWidget); // the alpha note
    expect(find.text('Read more in Learn ›'), findsOneWidget);
    expect(find.text('Well established'), findsWidgets);
    expect(find.byKey(const Key('session')), findsOneWidget);
    expect(find.textContaining('THIS SESSION · 41 MIN'), findsOneWidget);
  });

  testWidgets('Fit › Check the signal and Learn open from the tabs', (tester) async {
    await pumpMonitor(tester, replayedState());
    await tester.tap(find.byKey(const Key('tab-Fit')).first);
    await tester.pump();
    await tester.tap(find.byKey(const Key('tab-Check the signal')));
    await tester.pump();
    expect(find.byKey(const Key('experiment-eyes')), findsOneWidget);
    await tester.tap(find.text('Learn'));
    await tester.pump();
    expect(find.byKey(const Key('note-title')), findsOneWidget);
    expect(find.byKey(const Key('two-minutes')), findsNothing);
  });

  testWidgets("'What you're seeing' follows the measure that moved last", (tester) async {
    final s = replayedState();
    final moved = s.copyWith(observations: [...s.observations, ObservationSeen('hr_bpm', s.now - 20, direction: 'higher')]);
    await pumpMonitor(tester, moved, live: LiveView.signals);
    expect(find.text("WHAT YOU'RE SEEING · HEART RATE"), findsOneWidget);
  });

  testWidgets('Fit: touching and reading per sensor, an ear reading only when clean, the usual learnt', (tester) async {
    await pumpMonitor(
      tester,
      replayedState(sessions: 6, usual: false, contact: const {'AF7': 'good', 'AF8': 'noisy', 'TP9': 'good', 'TP10': 'settling'}),
      tab: MonitorTab.fit,
    );
    expect(find.text('Learning your usual · session 7 of 7'), findsOneWidget);
    expect(find.descendant(of: find.byKey(const Key('fit-TP9')), matching: find.textContaining('reading clean', findRichText: true)), findsOneWidget);
    expect(find.text('Move hair from under the right pad, then hold still'), findsOneWidget);
    expect(find.text('Lift hair behind your right ear'), findsOneWidget);
    final headline = tester.widget<Text>(find.byKey(const Key('headline'))).textSpan!.toPlainText();
    expect(headline, 'Almost there. AF8 is touching but not reading cleanly yet.');
    expect(head(tester).sensors.where((m) => m.dashed).map((m) => m.name), ['TP10']); // TP9 reads clean
    expect(find.byKey(const Key('fit-start')), findsNothing); // not yet 10 good seconds in a row
    final anyway = tester.widget<TextButton>(find.descendant(of: find.byKey(const Key('start-anyway')), matching: find.byType(TextButton)));
    expect(anyway.onPressed, isNull); // and not yet 2 minutes on Fit (ux pass Fi3)
    expect(tester.widget<Text>(find.byKey(const Key('start-anyway-in'))).data, 'available in 2:00');
  });

  testWidgets('Fit: "Start anyway" counts down, then after 2 minutes goes to Live', (tester) async {
    final s = replayedState(contact: const {'AF7': 'good', 'AF8': 'noisy', 'TP9': 'good', 'TP10': 'good'});
    tester.view.physicalSize = const Size(1280, 830);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    var state = s;
    late StateSetter set;
    await tester.pumpWidget(MaterialApp(
      theme: stripTheme(),
      home: StatefulBuilder(builder: (context, setter) {
        set = setter;
        return MonitorView(state: state, engineRunning: true, tab: MonitorTab.fit, onMark: (_) async => null);
      }),
    ));
    set(() => state = s.copyWith(now: s.now + 37));
    await tester.pump();
    expect(tester.widget<Text>(find.byKey(const Key('start-anyway-in'))).data, 'available in 1:23');
    set(() => state = s.copyWith(now: s.now + 121));
    await tester.pump();
    expect(find.byKey(const Key('start-anyway-in')), findsNothing);
    await tester.tap(find.text('Go to Live anyway'));
    await tester.pump();
    expect(find.byKey(const Key('two-minutes')), findsOneWidget);
  });

  testWidgets('Fit: Start goes to Live once both forehead sensors have read well for 10 s', (tester) async {
    await pumpMonitor(tester, replayedState(gap: false), tab: MonitorTab.fit);
    expect(find.text('Your usual range is ready'), findsOneWidget);
    await tester.tap(find.text('Go to Live'));
    await tester.pump();
    expect(find.byKey(const Key('two-minutes')), findsOneWidget);
  });

  testWidgets('Look back from the stored example: header, no score, the mismatch, patterns later', (tester) async {
    final pressed = await pumpMonitor(
      tester,
      withShown(const MonitorState(), example('lookback')),
      tab: MonitorTab.lookBack,
      hasPrevious: true,
      lookback: LookbackView.session,
    );
    expect(pressed.lookback, 1);
    final headline = tester.widget<Text>(find.byKey(const Key('headline'))).textSpan!.toPlainText();
    expect(headline, '2 minutes at your desk. No check-ins this time.');
    expect(find.text('8 s left out of the readings. Nothing is filled in over those gaps.'), findsOneWidget);
    expect(find.text("DIDN'T MATCH HOW YOU FELT"), findsOneWidget);
    expect(find.textContaining('Alpha share within usual · heart rate above usual', findRichText: true), findsOneWidget);
    expect(find.textContaining('No score.'), findsOneWidget);
    expect(find.text('0 below · 0 within · 2 above'), findsOneWidget);
    expect(find.text('Patterns appear after a few weeks of random check-ins.'), findsOneWidget);
    await tester.tap(find.text('‹ previous'));
    expect(pressed.previous, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Look back puts the check-ins first and counts them', (tester) async {
    await pumpMonitor(tester, withShown(const MonitorState(), lookbackOf(ended: now)), tab: MonitorTab.lookBack, lookback: LookbackView.session);
    final headline = tester.widget<Text>(find.byKey(const Key('headline'))).textSpan!.toPlainText();
    expect(headline, '41 minutes at your desk. You checked in 3 times.');
    expect(find.text('4 min 10 s left out of the readings. Nothing is filled in over those gaps.'), findsOneWidget);
  });

  testWidgets('Look back before the usual range is ready says so and gives no score', (tester) async {
    await pumpMonitor(tester, withShown(const MonitorState(), lookbackOf(usual: false)), tab: MonitorTab.lookBack, lookback: LookbackView.session);
    expect(find.text('Learning your usual · session 4 of 7'), findsOneWidget);
    expect(find.textContaining('No score.'), findsOneWidget);
  });

  testWidgets('the window app shows the engine is not running until it connects', (tester) async {
    final dir = Directory.systemTemp.createTempSync('monitor');
    addTearDown(() => dir.deleteSync(recursive: true));
    final marker = FirstRunMarker('${dir.path}/first_run_done')..write(); // first run is over
    final c = MonitorController(find: () async => null, marker: marker);
    addTearDown(c.dispose);
    tester.view.physicalSize = const Size(1280, 830);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MonitorApp(controller: c));
    expect(find.text('Engine not running'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
