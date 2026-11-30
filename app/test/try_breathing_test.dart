// 017 decision 3: Try it's slow breathing (a minute as usual, three paced at six a minute, a minute
// as usual), measured by the engine (`breathe_measure`, answered from the stored `breathe`
// example), and the list with nothing on it that is not built.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mufuse_strip/src/monitor_parts.dart';
import 'package:mufuse_strip/src/monitor_try.dart';
import 'package:mufuse_strip/src/try_it_logic.dart';

import 'fonts.dart';
import 'monitor_fixture.dart';
import 'monitor_rig.dart';

String headline(WidgetTester tester) => tester.widget<Text>(find.byKey(const Key('try-headline'))).textSpan!.toPlainText();

/// A text's words, its non-breaking spaces read as spaces.
String text(WidgetTester tester, String key) => tester.widget<Text>(find.byKey(Key(key))).data!.replaceAll(' ', ' ');

Future<double> startBreathing(WidgetTester tester, Rig rig, {Size size = const Size(1280, 830)}) async {
  await rig.pump(tester, tab: MonitorTab.tryIt, size: size);
  await tester.tap(find.byKey(const Key('experiment-breathing')));
  await tester.pump();
  await tester.tap(find.byKey(const Key('guess-grow')));
  await tester.pump();
  await tester.tap(find.byKey(const Key('try-start')));
  await tester.pump();
  return rig.state.value.now;
}

void main() {
  setUpAll(loadFonts);

  testWidgets('the list shows only what can be started, and nothing says "coming later"', (tester) async {
    await Rig(replayedState()).pump(tester, tab: MonitorTab.tryIt);
    expect(find.textContaining('later update'), findsNothing);
    expect(find.textContaining('coming'), findsNothing);
    expect(find.byKey(const Key('experiment-oxygen')), findsNothing);
    expect(find.byKey(const Key('experiment-beforeAfter')), findsNothing);
    expect(find.text('Blood oxygen blocks'), findsNothing);
    expect(find.text('Before and after'), findsNothing);
    for (final e in listed) {
      expect(experiments[e]!.ready, isTrue, reason: e.name);
      expect(find.byKey(Key('experiment-${e.name}')), findsOneWidget, reason: e.name);
    }
    expect(find.text('Slow breathing'), findsOneWidget);
    expect(find.text('5 min · your pulse with your breath'), findsOneWidget);
  });

  testWidgets('slow breathing: predict, a minute as usual, three paced with the guide, a minute as usual, the swing per part', (tester) async {
    final rig = Rig(replayedState());
    await rig.pump(tester, tab: MonitorTab.tryIt);
    await tester.tap(find.byKey(const Key('experiment-breathing')));
    await tester.pump();
    expect(find.text('SLOW BREATHING · EXPERIMENTAL'), findsOneWidget); // the tier of the beat-to-beat note
    expect(headline(tester), 'When you breathe slowly, the beat-to-beat swing will…');
    final start = tester.widget<TextButton>(find.ancestor(of: find.text('Start'), matching: find.byType(TextButton)));
    expect(start.onPressed, isNull); // predict first
    await tester.tap(find.byKey(const Key('guess-grow')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('try-start')));
    await tester.pump();
    final t0 = rig.state.value.now;
    expect(headline(tester), '1 of 3. Breathe as you usually do.');
    expect(find.byKey(const Key('ring')), findsOneWidget);
    for (var k = 1; k <= 300; k++) {
      await rig.second(tester, t0 + k, bpm: 70);
      if (k == 30) expect(rig.asked.chimes, 0);
      if (k == 62) {
        expect(headline(tester), '2 of 3. Breathe with the circle, six breaths a minute.');
        expect(rig.asked.chimes, 1);
        expect(find.byKey(const Key('breath-guide')), findsOneWidget);
        expect(text(tester, 'breath-word'), 'Breathe in');
        expect(text(tester, 'breath-left'), '3');
        expect(text(tester, 'pace-left'), '2:58 of pacing left');
      }
      if (k == 67) expect(text(tester, 'breath-word'), 'Breathe out');
      if (k == 250) {
        expect(headline(tester), '3 of 3. Breathe as you usually do again.');
        expect(find.byKey(const Key('breath-guide')), findsNothing);
      }
      expect(tester.takeException(), isNull);
    }
    expect(rig.asked.chimes, 3); // the end of each part
    expect(rig.asked.breathe, [breatheCommand(breatheRun(t0))]);
    await tester.pump();
    expect(headline(tester), 'What the beat-to-beat swing did.');
    expect(text(tester, 'breathe-summary'), 'The beat-to-beat swing was larger while pacing (179 ms) than before (109 ms).');
    expect(text(tester, 'swing-before'), '109 ms');
    expect(text(tester, 'swing-pace'), '179 ms');
    expect(find.byKey(const Key('swing-after')), findsNothing); // the example has no "after"
    expect(text(tester, 'swing-after-none'), 'not enough clean pulse in that part');
    expect(find.byKey(const Key('breathe-tier')), findsOneWidget);
    expect(tester.widget<Tier>(find.byKey(const Key('breathe-tier'))).text, 'Experimental');
    for (final word in ['relax', 'calm', 'stress', 'health', 'better', 'score', 'well done']) {
      expect(find.textContaining(word), findsNothing, reason: word);
    }
    await tester.tap(find.text('What else could explain it ›'));
    await tester.pump();
    expect(find.textContaining('speed up a little on each breath in'), findsOneWidget);
    expect(find.textContaining('loose band'), findsOneWidget);
    expect(find.byKey(const Key('no-difference')), findsOneWidget);
    await tester.tap(find.byKey(const Key('try-done')));
    await tester.pump();
    expect(find.byKey(const Key('done-today-breathing')), findsOneWidget);
  });

  testWidgets('a measure that fails says so and can be asked again', (tester) async {
    final rig = Rig(replayedState())..breatheError = 'not connected';
    final t0 = await startBreathing(tester, rig);
    for (var k = 1; k <= 300; k++) {
      await rig.second(tester, t0 + k);
    }
    await tester.pump();
    expect(text(tester, 'breathe-error'), 'The engine could not measure it (not connected).');
    expect(find.byKey(const Key('breathe-summary')), findsNothing);
    rig.breatheError = null;
    await tester.tap(find.byKey(const Key('breathe-again')));
    await tester.pump();
    await tester.pump();
    expect(rig.asked.breathe, hasLength(2));
    expect(text(tester, 'breathe-summary'), startsWith('The beat-to-beat swing was larger'));
  });

  testWidgets('Stop during pacing goes back to the guess', (tester) async {
    final rig = Rig(replayedState());
    final t0 = await startBreathing(tester, rig);
    for (var k = 1; k <= 70; k++) {
      await rig.second(tester, t0 + k);
    }
    await tester.tap(find.text('Stop'));
    await tester.pump();
    expect(find.byKey(const Key('guess-grow')), findsOneWidget);
    for (var k = 71; k <= 300; k++) {
      await rig.second(tester, t0 + k);
    }
    expect(rig.asked.breathe, isEmpty);
  });

  testWidgets('the beat-to-beat note leads to slow breathing', (tester) async {
    await Rig(replayedState()).pump(tester, tab: MonitorTab.learn);
    await tester.scrollUntilVisible(find.byKey(const Key('note-beat-to-beat')), 120, scrollable: find.descendant(of: find.byType(ListView), matching: find.byType(Scrollable)).first);
    await tester.tap(find.byKey(const Key('note-beat-to-beat')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('try-it')));
    await tester.pump();
    expect(find.text('SLOW BREATHING · EXPERIMENTAL'), findsOneWidget);
  });

  for (final size in const [Size(1280, 830), Size(1024, 768)]) {
    testWidgets('no overflow while pacing and on a result with no part measured at ${size.width.toInt()}', (tester) async {
      final rig = Rig(replayedState())
        ..breatheReply = {
          'type': 'breathe',
          'phases': [
            for (final n in ['before', 'pace', 'after']) {'name': n, 'swing_ms': null},
          ],
        };
      final t0 = await startBreathing(tester, rig, size: size);
      for (var k = 1; k <= 300; k++) {
        await rig.second(tester, t0 + k);
        if (k % 20 == 0) await tester.pump(const Duration(milliseconds: 600)); // the guide between seconds
        expect(tester.takeException(), isNull);
      }
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(find.text('not enough clean pulse in that part'), findsNWidgets(3));
      expect(text(tester, 'breathe-summary'), 'There was not enough clean pulse while pacing to compare.');
      await tester.tap(find.text('What else could explain it ›'));
      await tester.pump();
      expect(tester.takeException(), isNull);
    });
  }
}
