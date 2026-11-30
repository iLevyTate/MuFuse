// The window's later tabs and pages (015 stages 3b, 5, 6): Learn, Try it, Look back's patterns,
// Settings and first run, replayed from the stored examples and driven second by second.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mufuse_strip/src/first_run.dart';
import 'package:mufuse_strip/src/monitor_parts.dart';
import 'package:mufuse_strip/src/monitor_state.dart';
import 'package:mufuse_strip/src/monitor_try.dart';
import 'package:mufuse_strip/src/monitor_view.dart';
import 'package:mufuse_strip/src/theme.dart';

import 'examples.dart';
import 'fonts.dart';
import 'monitor_fixture.dart';

const sizes = [Size(1280, 830), Size(1024, 768)];

/// What the window asked for.
class Asked {
  var chimes = 0, finished = 0, shown = 0, forgets = 0, fetches = 0, exports = 0;
  final tones = <bool>[];
  final watching = <bool>[];
  final used = <String>[];
}

/// The window, its state changed from the test as the engine would change it.
class Rig {
  Rig(MonitorState s, {bool firstRun = false}) : state = ValueNotifier(s), firstRun = ValueNotifier(firstRun);
  final ValueNotifier<MonitorState> state;
  final ValueNotifier<bool> firstRun;
  final asked = Asked();
  String? exportError;

  MonitorActions get actions => MonitorActions(
        chime: () async {
          asked.chimes++;
          return null;
        },
        setTone: (on) async {
          asked.tones.add(on);
          state.value = state.value.copyWith(tone: on);
          return null;
        },
        watchModel: asked.watching.add,
        fetchModel: ({bool small = false}) async {
          asked.fetches++;
          return null;
        },
        useModel: (file) async {
          asked.used.add(file);
          return null;
        },
        export: () async {
          asked.exports++;
          return (exportError, exportError == null ? r'C:\Users\a\Documents\MuFuse export 2026-11-29 12-00' : null);
        },
        forget: () async {
          asked.forgets++;
          state.value = state.value.copyWith(forgetting: true);
          return null;
        },
        finishFirstRun: () {
          asked.finished++;
          firstRun.value = false;
        },
        showFirstRun: () {
          asked.shown++;
          firstRun.value = true;
        },
      );

  Future<void> pump(WidgetTester tester, {MonitorTab tab = MonitorTab.live, Size size = const Size(1280, 830), Key? boundary}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final actions = this.actions;
    await tester.pumpWidget(MaterialApp(
      theme: stripTheme(),
      home: RepaintBoundary(
        key: boundary,
        child: ValueListenableBuilder<bool>(
          valueListenable: firstRun,
          builder: (_, first, _) => ValueListenableBuilder<MonitorState>(
            valueListenable: state,
            builder: (_, s, _) => MonitorView(
              state: s,
              engineRunning: true,
              tab: tab,
              onMark: (_) async => null,
              actions: actions,
              firstRun: first,
            ),
          ),
        ),
      ),
    ));
    await tester.pump();
  }

  /// One second more, at `t`.
  Future<void> second(WidgetTester tester, double t, {double? alpha = .3, double? bpm = 64, Map<String, String>? contact}) async {
    state.value = tick(state.value, t, alpha: alpha, bpm: bpm, contact: contact);
    await tester.pump();
  }
}

/// The alpha share of each block of the eyes run: open .20, closed .40, round 3 closed without a reading.
double? eyesAlpha(int k) {
  final block = (k - 1) ~/ 20;
  if (block == 5 && k > 100 + 5) return null; // only 5 seconds of round 3's closed block read
  return block.isEven ? .2 : .4;
}

RoundsPainter rounds(WidgetTester tester) => tester.widget<CustomPaint>(find.byKey(const Key('rounds'))).painter! as RoundsPainter;

String headline(WidgetTester tester) => tester.widget<Text>(find.byKey(const Key('try-headline'))).textSpan!.toPlainText();

void main() {
  setUpAll(loadFonts);

  group('Learn', () {
    testWidgets('lists every note with its tier and the measures it explains, and opens one', (tester) async {
      final rig = Rig(replayedState());
      await rig.pump(tester, tab: MonitorTab.learn);
      expect(find.byKey(const Key('note-alpha')), findsOneWidget);
      expect(find.text('alpha_share · af7_alpha_share · af8_alpha_share'), findsWidgets);
      expect(tester.widget<Text>(find.byKey(const Key('note-title'))).data, 'Alpha share');
      for (final tier in ['Well established', 'Personal pattern', 'Experimental', 'Not shown']) {
        expect(find.text(tier), findsWidgets, reason: tier);
      }
      final faint = tester.widget<Tier>(find.ancestor(of: find.text('Not shown').first, matching: find.byType(Tier)));
      expect(faint.kind, TierKind.faint);
      await tester.tap(find.byKey(const Key('note-heart-rate')));
      await tester.pump();
      expect(tester.widget<Text>(find.byKey(const Key('note-title'))).data, 'Heart rate');
      expect(find.text('WHAT ELSE MOVES IT'), findsOneWidget);
      expect(find.byKey(const Key('moves-it')), findsOneWidget);
      expect(find.text('SOURCES'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('without notes it says where they come from', (tester) async {
      final rig = Rig(const MonitorState());
      await rig.pump(tester, tab: MonitorTab.learn);
      expect(find.text('Reading the notes…'), findsOneWidget);
    });
  });

  group('Try it', () {
    testWidgets('the list: three to start, three for later and not startable', (tester) async {
      final rig = Rig(replayedState());
      await rig.pump(tester, tab: MonitorTab.tryIt);
      expect(find.text('Coming in a later update'), findsNWidgets(3));
      await tester.tap(find.byKey(const Key('experiment-breathing')));
      await tester.pump();
      expect(find.text('EYES CLOSED VS OPEN · WELL ESTABLISHED'), findsOneWidget);
      for (final word in ['points', 'streak', 'score']) {
        expect(find.textContaining(word), findsNothing);
      }
    });

    testWidgets('eyes closed vs open: predict, three rounds with a chime at each block end, the means, what else', (tester) async {
      final rig = Rig(replayedState());
      await rig.pump(tester, tab: MonitorTab.tryIt);
      final start = tester.widget<TextButton>(find.ancestor(of: find.text('Start'), matching: find.byType(TextButton)));
      expect(start.onPressed, isNull); // predict first
      await tester.tap(find.byKey(const Key('guess-rise')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('try-start')));
      await tester.pump();
      expect(headline(tester), 'Round 1 of 3. Eyes open, look at the screen.');
      for (var k = 1; k <= 120; k++) {
        await rig.second(tester, now + k, alpha: eyesAlpha(k));
        if (k == 30) {
          expect(headline(tester), 'Round 1 of 3. Close your eyes and rest.');
          expect(rounds(tester).run.mean(0), closeTo(.2, 1e-9));
        }
        if (k == 50) expect(headline(tester), 'Round 2 of 3. Eyes open, look at the screen.');
      }
      expect(rig.asked.chimes, 6); // the end of each 20 s block
      final run = rounds(tester).run;
      expect([for (var i = 0; i < 6; i++) run.mean(i)], [closeTo(.2, 1e-9), closeTo(.4, 1e-9), closeTo(.2, 1e-9), closeTo(.4, 1e-9), closeTo(.2, 1e-9), isNull]);
      expect(headline(tester), 'Alpha share was higher with eyes closed in 2 of 2 rounds with a reading.');
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('What else could explain it ›'));
      await tester.pump();
      expect(find.byKey(const Key('no-difference')), findsOneWidget);
      expect(find.textContaining('Feeling drowsy also raises alpha'), findsWidgets);
      await tester.tap(find.byKey(const Key('try-done')));
      await tester.pump();
      expect(find.byKey(const Key('step-predict')), findsOneWidget);
    });

    testWidgets('the chime can be switched off', (tester) async {
      final rig = Rig(replayedState());
      await rig.pump(tester, tab: MonitorTab.tryIt);
      await tester.tap(find.byKey(const Key('chime-switch')));
      await tester.tap(find.byKey(const Key('guess-same')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('try-start')));
      await tester.pump();
      for (var k = 1; k <= 45; k++) {
        await rig.second(tester, now + k);
      }
      expect(rig.asked.chimes, 0);
    });

    testWidgets('eyes, jaw and movement: three 10 s prompts with the trace, the seconds left out, the note', (tester) async {
      final rig = Rig(replayedState());
      await rig.pump(tester, tab: MonitorTab.tryIt);
      await tester.tap(find.byKey(const Key('experiment-tour')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('guess-clench')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('try-start')));
      await tester.pump();
      expect(headline(tester), '1 of 3. Blink a few times, firmly.');
      expect(find.byKey(const Key('tour-trace')), findsOneWidget);
      for (var k = 1; k <= 30; k++) {
        final moved = k > 20 && k <= 26; // turning the head: those seconds are left out
        await rig.second(tester, now + k, alpha: moved ? null : .3, contact: k > 10 && k <= 13 ? const {'AF7': 'noisy', 'AF8': 'good'} : null);
        if (k == 15) expect(headline(tester), '2 of 3. Clench your jaw, then let go.');
      }
      expect(find.text('0 of 10 s left out'), findsOneWidget);
      expect(find.text('3 of 10 s left out'), findsOneWidget);
      expect(find.text('6 of 10 s left out'), findsOneWidget);
      await tester.tap(find.text('What else could explain it ›'));
      await tester.pump();
      expect(find.text('WHAT IS NOT YOUR BRAIN'), findsOneWidget);
      expect(find.textContaining('Much of what the forehead sensors pick up is not the brain'), findsOneWidget);
      await tester.tap(find.byKey(const Key('try-done')));
      await tester.pump();
      expect(find.text('1 min · what is not your brain · done'), findsOneWidget);
    });

    testWidgets('count your heartbeat: 30 s, your count, the beats the headband saw and the gap', (tester) async {
      final rig = Rig(replayedState());
      await rig.pump(tester, tab: MonitorTab.tryIt);
      await tester.tap(find.byKey(const Key('experiment-heart')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('guess-sometimes')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('try-start')));
      await tester.pump();
      for (var k = 1; k <= 30; k++) {
        await rig.second(tester, now + k, bpm: k.isEven ? 66 : 70);
      }
      expect(rig.asked.chimes, 1);
      expect(headline(tester), 'How many beats did you count?');
      await tester.enterText(find.byKey(const Key('heart-count')), '31');
      await tester.pump();
      await tester.tap(find.byKey(const Key('heart-see')));
      await tester.pump();
      expect(tester.widget<Text>(find.byKey(const Key('heart-seen'))).data, '34'); // 68 bpm for half a minute
      expect(tester.widget<Text>(find.byKey(const Key('heart-gap'))).data, '3');
      expect(headline(tester), 'You counted 31. The headband saw 34.');
      for (final word in ['score', 'good', 'bad', 'accura', 'well done']) {
        expect(find.textContaining(word), findsNothing, reason: word);
      }
      await tester.tap(find.text('What else could explain it ›'));
      await tester.pump();
      expect(find.text('COUNTING YOUR HEARTBEAT'), findsOneWidget);
      await tester.tap(find.byKey(const Key('try-done')));
      await tester.pump();
      expect(find.text('1 min · guess, then see · last gap: 3 beats'), findsOneWidget);
    });

    for (final size in sizes) {
      testWidgets('no overflow mid-run and on each result at ${size.width.toInt()}', (tester) async {
        final rig = Rig(replayedState());
        await rig.pump(tester, tab: MonitorTab.tryIt, size: size);
        for (final e in [Experiment.eyes, Experiment.tour, Experiment.heart]) {
          await tester.tap(find.byKey(Key('experiment-${e.name}')));
          await tester.pump();
          await tester.tap(find.byWidgetPredicate((w) => w.key is ValueKey<String> && (w.key! as ValueKey<String>).value.startsWith('guess-')).first);
          await tester.pump();
          await tester.tap(find.byKey(const Key('try-start')));
          await tester.pump();
          final t0 = rig.state.value.now;
          for (var k = 1; k <= 121; k++) {
            await rig.second(tester, t0 + k, alpha: .3);
            expect(tester.takeException(), isNull);
          }
          if (e == Experiment.heart) {
            await tester.enterText(find.byKey(const Key('heart-count')), '30');
            await tester.pump();
            await tester.tap(find.byKey(const Key('heart-see')));
            await tester.pump();
          }
          expect(tester.takeException(), isNull);
          await tester.tap(find.text('What else could explain it ›'));
          await tester.pump();
          expect(tester.takeException(), isNull);
          await tester.tap(find.byKey(const Key('try-done')));
          await tester.pump();
        }
      });
    }
  });

  group('Look back patterns', () {
    testWidgets('each pattern with its n, its effect in points and "Hypothesis"', (tester) async {
      final s = replayedState().copyWith(shown: () => Lookback.of(lookbackOf(ended: now)), patterns: () => Patterns.of(example('patterns')));
      await Rig(s).pump(tester, tab: MonitorTab.lookBack);
      expect(
        find.text('When you answered “worry” after blink rate higher (n = 5): 3 of 5 times, +40 points against all your random check-ins.'),
        findsOneWidget,
      );
      expect(find.text('Hypothesis'), findsNWidgets(2)); // the row's and the footnote's
    });

    testWidgets('with none yet it says how many random check-ins are answered', (tester) async {
      final s = replayedState().copyWith(shown: () => Lookback.of(lookbackOf(ended: now)), patterns: () => const Patterns(answered: 4));
      await Rig(s).pump(tester, tab: MonitorTab.lookBack, size: const Size(1024, 768));
      expect(find.text('Patterns appear after a few weeks of random check-ins (4 answered so far).'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('Settings', () {
    MonitorState withModel() => replayedState().copyWith(
          model: () => ModelStatus.of({...example('model'), 'fetching': false, 'progress': null, 'own': ['mine.gguf']}),
        );

    testWidgets('the gear opens it; it watches the model, switches the tone and exports', (tester) async {
      final rig = Rig(withModel());
      await rig.pump(tester);
      await tester.tap(find.byKey(const Key('settings')));
      await tester.pump();
      expect(find.byKey(const Key('settings-sheet')), findsOneWidget);
      expect(rig.asked.watching, [true]);
      expect(find.text('No chat model installed yet. Chat answers from its notes until one is.'), findsOneWidget);
      await tester.tap(find.byKey(const Key('model-download')));
      await tester.pump();
      expect(rig.asked.fetches, 1);
      await tester.tap(find.byKey(const Key('use-mine.gguf')));
      await tester.pump();
      expect(rig.asked.used, ['mine.gguf']);
      await tester.tap(find.byKey(const Key('settings-tone')));
      await tester.pump();
      expect(rig.asked.tones, [false]);
      expect(tester.widget<Switch>(find.byKey(const Key('settings-tone'))).value, isFalse);
      await tester.tap(find.byKey(const Key('export')));
      await tester.pump();
      await tester.pump();
      expect(rig.asked.exports, 1);
      expect(find.text(r'C:\Users\a\Documents\MuFuse export 2026-11-29 12-00'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.tap(find.byKey(const Key('settings-close')));
      await tester.pump();
      expect(find.byKey(const Key('settings-sheet')), findsNothing);
      expect(rig.asked.watching, [true, false]);
    });

    testWidgets('a download under way shows its progress', (tester) async {
      final rig = Rig(replayedState().copyWith(model: () => ModelStatus.of(example('model'))));
      await rig.pump(tester);
      await tester.tap(find.byKey(const Key('settings')));
      await tester.pump();
      expect(find.text('Downloading · 812 of 2497 MB'), findsOneWidget);
    });

    testWidgets('Delete everything asks once, naming what goes; only the confirm sends it', (tester) async {
      final rig = Rig(withModel());
      await rig.pump(tester);
      await tester.tap(find.byKey(const Key('settings')));
      await tester.pump();
      await tester.ensureVisible(find.byKey(const Key('delete-everything')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('delete-everything')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('delete-what')), findsOneWidget);
      expect(find.textContaining('the key that encrypts them'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(rig.asked.forgets, 0);
      await tester.tap(find.byKey(const Key('delete-everything')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('confirm-delete')));
      await tester.pumpAndSettle();
      expect(rig.asked.forgets, 1);
      expect(find.text('Deleting… the engine stops and removes everything.'), findsWidgets);
      expect(tester.takeException(), isNull);
    });

    testWidgets('first run can be shown again from settings', (tester) async {
      final rig = Rig(withModel());
      await rig.pump(tester);
      await tester.tap(find.byKey(const Key('settings')));
      await tester.pump();
      await tester.ensureVisible(find.text('Show them again'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Show them again'));
      await tester.pump();
      expect(rig.asked.shown, 1);
      expect(find.byKey(const Key('first-run-welcome')), findsOneWidget);
    });

    for (final size in sizes) {
      testWidgets('no overflow at ${size.width.toInt()}', (tester) async {
        final rig = Rig(replayedState().copyWith(model: () => ModelStatus.of({...example('model'), 'own': ['a.gguf', 'b.gguf']})));
        await rig.pump(tester, size: size);
        await tester.tap(find.byKey(const Key('settings')));
        await tester.pump();
        expect(tester.takeException(), isNull);
      });
    }
  });

  group('First run', () {
    testWidgets('welcome, privacy, the chat model with its download, the headband, then Fit', (tester) async {
      final rig = Rig(replayedState().copyWith(model: () => ModelStatus.of({...example('model'), 'fetching': false, 'progress': null})), firstRun: true);
      await rig.pump(tester);
      expect(find.byKey(const Key('settings')), findsNothing);
      expect(find.text('Live'), findsNothing); // no tabs yet
      expect(find.text(welcomeText), findsOneWidget);
      await tester.tap(find.byKey(const Key('first-run-next')));
      await tester.pump();
      expect(find.byKey(const Key('first-run-privacy')), findsOneWidget);
      expect(find.textContaining('Encrypted on this Windows account', findRichText: true), findsOneWidget);
      expect(find.textContaining('Delete everything', findRichText: true), findsOneWidget);
      expect(find.textContaining('Nothing leaves the computer', findRichText: true), findsOneWidget);
      await tester.tap(find.byKey(const Key('first-run-next')));
      await tester.pump();
      expect(rig.asked.watching, [true]);
      expect(find.text('For the journaling chat MuFuse needs its local language model, about 2.5 GB.'), findsOneWidget);
      await tester.tap(find.byKey(const Key('model-download')));
      await tester.pump();
      expect(rig.asked.fetches, 1);
      rig.state.value = rig.state.value.copyWith(model: () => ModelStatus.of(example('model')));
      await tester.pump();
      expect(find.text('812 of 2497 MB · it carries on while you continue'), findsOneWidget);
      rig.state.value = rig.state.value.copyWith(
        model: () => ModelStatus.of({...example('model'), 'fetching': false, 'progress': null, 'error': 'checksum did not match'}),
      );
      await tester.pump();
      expect(find.text('The download stopped: checksum did not match'), findsOneWidget);
      expect(find.text('Try again'), findsOneWidget);
      await tester.tap(find.byKey(const Key('first-run-next')));
      await tester.pump();
      expect(rig.asked.watching, [true, false]);
      expect(find.text(headbandText), findsOneWidget);
      expect(find.text('Headband connected'), findsOneWidget);
      await tester.tap(find.text('Go to Fit'));
      await tester.pump();
      expect(rig.asked.finished, 1);
      expect(find.text('GETTING A GOOD READING'), findsOneWidget); // Fit
    });

    testWidgets('skipping writes the marker too', (tester) async {
      final rig = Rig(replayedState(), firstRun: true);
      await rig.pump(tester);
      await tester.tap(find.byKey(const Key('first-run-skip')));
      await tester.pump();
      expect(rig.asked.finished, 1);
      expect(find.byKey(const Key('settings')), findsOneWidget);
    });

    for (final size in sizes) {
      testWidgets('no overflow on any page at ${size.width.toInt()}', (tester) async {
        final rig = Rig(replayedState().copyWith(model: () => ModelStatus.of(example('model'))), firstRun: true);
        await rig.pump(tester, size: size);
        for (var i = 0; i < 4; i++) {
          expect(tester.takeException(), isNull);
          if (i < 3) await tester.tap(find.byKey(const Key('first-run-next')));
          await tester.pump();
        }
      });
    }
  });
}
