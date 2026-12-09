// The UI/UX pass (specs/015-brain-monitor/ux-pass.md), one test or more per item, named by its id.

import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mufuse_strip/src/first_run.dart';
import 'package:mufuse_strip/src/monitor_charts.dart';
import 'package:mufuse_strip/src/monitor_live.dart';
import 'package:mufuse_strip/src/monitor_paint.dart';
import 'package:mufuse_strip/src/monitor_parts.dart';
import 'package:mufuse_strip/src/monitor_state.dart';
import 'package:mufuse_strip/src/monitor_try.dart';
import 'package:mufuse_strip/src/monitor_view.dart';
import 'package:mufuse_strip/src/notes.dart';
import 'package:mufuse_strip/src/theme.dart';
import 'package:mufuse_strip/src/try_it_logic.dart';

import 'examples.dart';
import 'fonts.dart';
import 'monitor_fixture.dart';
import 'monitor_rig.dart';

const sizes = [Size(1280, 830), Size(1024, 768)];

/// The window on `tab`, without the rig's actions: engine running or not.
Future<void> pumpView(
  WidgetTester tester,
  MonitorState state, {
  MonitorTab tab = MonitorTab.live,
  LiveView live = LiveView.overview,
  bool engineRunning = true,
  Size size = const Size(1280, 830),
  VoidCallback? onNext,
  VoidCallback? onPrevious,
  LookbackView lookback = LookbackView.day,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(const SizedBox()); // a fresh window each time, on the tab asked for
  await tester.pumpWidget(MaterialApp(
    theme: stripTheme(),
    home: MonitorView(
      state: state,
      engineRunning: engineRunning,
      tab: tab,
      live: live,
      lookback: lookback,
      onMark: (_) async => null,
      onPrevious: onPrevious,
      onNext: onNext,
      hasPrevious: onPrevious != null,
      hasNext: onNext != null,
    ),
  ));
  await tester.pump();
}

/// The text of each `waiting` line on screen.
List<String> waitingLines(WidgetTester tester) =>
    [for (final w in tester.widgetList<Text>(find.byKey(const Key('waiting')))) w.data!];

MButton button(WidgetTester tester, Key key) => tester.widget<MButton>(find.byKey(key));

/// The engine there, the headband not yet.
MonitorState helloOnly() => reduceMonitor(const MonitorState(), example('hello'));

/// The first `n` seconds of a sitting, raw signal and all.
MonitorState firstSeconds(int n) {
  var s = helloOnly();
  for (var i = 1; i <= n; i++) {
    s = reduceMonitor(tick(s, now + i), {...example('monitor_raw'), 't': now + i});
  }
  return s;
}

void main() {
  setUpAll(loadFonts);

  group('Everywhere', () {
    testWidgets('G1 every tab keeps the same pills and the gear; Look back\'s way back sits by its date', (tester) async {
      final state = replayedState().copyWith(shown: () => Lookback.of(lookbackOf(ended: now)), day: () => Day.of(dayOf()));
      for (final tab in MonitorTab.values) {
        await pumpView(tester, state, tab: tab, onPrevious: () {});
        expect(find.text('Forehead reading'), findsOneWidget, reason: tab.name);
        expect(find.text('Recording · private'), findsOneWidget, reason: tab.name);
        expect(find.byKey(const Key('settings')), findsOneWidget, reason: tab.name);
        expect(find.text('Headband connected'), findsNothing, reason: tab.name);
        if (tab == MonitorTab.lookBack) {
          expect(tester.getRect(find.byKey(const Key('previous-day'))).top, greaterThan(64)); // below the top bar
        }
      }
    });

    testWidgets('G2 the marks sit in the same place, the same size, on both Live views', (tester) async {
      final rects = <Rect>[];
      for (final live in LiveView.values) {
        await pumpView(tester, replayedState(), live: live);
        rects.add(tester.getRect(find.text('Mark this moment')));
        expect(tester.getRect(find.text("Doesn't match how I feel")).top, lessThan(200), reason: 'in the header');
      }
      expect(rects[0], rects[1]);
    });

    testWidgets('G3 no caption under 10.5 px mono or 11 px sans, on any page', (tester) async {
      final state = replayedState().copyWith(
        shown: () => Lookback.of(lookbackOf(ended: now)),
        patterns: () => Patterns.of(example('patterns')),
        day: () => Day.of(dayOf()),
      );
      for (final (tab, live) in [
        (MonitorTab.live, LiveView.overview),
        (MonitorTab.live, LiveView.signals),
        (MonitorTab.fit, LiveView.overview),
        (MonitorTab.lookBack, LiveView.overview),
        (MonitorTab.learn, LiveView.overview),
      ]) {
        await pumpView(tester, state, tab: tab, live: live);
        for (final p in tester.renderObjectList<RenderParagraph>(find.byType(RichText))) {
          void walk(InlineSpan span, TextStyle inherited) {
            final style = inherited.merge(span.style);
            if (span is TextSpan && (span.text ?? '').trim().isNotEmpty) {
              final floor = style.fontFamily == mono ? minMono : minSans;
              expect(style.fontSize, greaterThanOrEqualTo(floor), reason: '${tab.name} ${live.name}: "${span.text}"');
            }
            if (span is TextSpan) {
              for (final c in span.children ?? const <InlineSpan>[]) {
                walk(c, style);
              }
            }
          }

          walk(p.text, const TextStyle(fontSize: 14));
        }
      }
      expect(() => chartMono(9.5), throwsAssertionError); // the painters' captions too
      expect(() => chartSans(10), throwsAssertionError);
    });

    test('G4 a model file reads as its name', () {
      expect(modelName('Qwen3.5-4B-Q4_K_M.gguf'), 'Qwen3.5 4B');
      expect(modelName('Qwen_Qwen3-4B-Instruct-2507-Q4_K_M.gguf'), 'Qwen3 4B Instruct 2507');
      expect(modelName('my-own-model.Q4_K_M.gguf'), 'my own model');
      expect(modelName('plain.gguf'), 'plain');
    });

    for (final size in sizes) {
      testWidgets('G5 with no engine every card says so in one line, at ${size.width.toInt()}', (tester) async {
        for (final live in LiveView.values) {
          await pumpView(tester, const MonitorState(), live: live, engineRunning: false, size: size);
          expect(waitingLines(tester), isNotEmpty);
          expect(waitingLines(tester).toSet(), {noEngineText}, reason: live.name);
          expect(tester.takeException(), isNull);
        }
        await pumpView(tester, const MonitorState(), tab: MonitorTab.fit, engineRunning: false, size: size);
        expect(waitingLines(tester), contains(noEngineText));
      });
    }

    testWidgets('G5 the engine there and no headband yet: "waiting for a reading"', (tester) async {
      for (final live in LiveView.values) {
        await pumpView(tester, helloOnly(), live: live);
        expect(waitingLines(tester), contains(noSignalText), reason: live.name);
        expect(waitingLines(tester), isNot(contains(noEngineText)));
      }
      await pumpView(tester, helloOnly(), tab: MonitorTab.fit);
      expect(waitingLines(tester), contains(noSignalText)); // the blink card
      await pumpView(tester, helloOnly(), live: LiveView.signals);
      expect(waitingLines(tester), contains('Waiting for a pulse in the light on the forehead.'));
    });

    testWidgets('G5 the first seconds: the lines say they need a few more, the bars already show', (tester) async {
      await pumpView(tester, firstSeconds(2));
      expect(waitingLines(tester), [fewSecondsText]); // the two-minute card only
      expect(find.byKey(const Key('band-alpha')), findsOneWidget);
      await pumpView(tester, firstSeconds(2), live: LiveView.signals);
      expect(waitingLines(tester), contains(fewSecondsText));
      await pumpView(tester, firstSeconds(4));
      expect(waitingLines(tester), isEmpty);
    });
  });

  group('First run', () {
    Future<Rig> open(WidgetTester tester, MonitorState s, {int to = 0, Size size = const Size(1280, 830)}) async {
      final rig = Rig(s, firstRun: true);
      await tester.pumpWidget(const SizedBox()); // first run from its first page
      await rig.pump(tester, size: size);
      for (var i = 0; i < to; i++) {
        await tester.tap(find.byKey(const Key('first-run-next')));
        await tester.pump();
      }
      return rig;
    }

    final offer = ModelStatus.of({...example('model'), 'fetching': false, 'progress': null});

    testWidgets('F1 the card hugs its content, never under 420 px, with a drawing on three pages', (tester) async {
      await open(tester, replayedState());
      final card = tester.getRect(find.byKey(const Key('first-run-welcome')));
      expect(card.height, greaterThanOrEqualTo(420));
      expect(card.height, lessThan(500));
      expect(card.center.dy, closeTo(64 + 16 + (830 - 64 - 40) / 2, 2)); // centred in the page
      expect(find.byKey(const Key('drawing-head')), findsOneWidget);
      await tester.tap(find.byKey(const Key('first-run-next')));
      await tester.pump();
      expect(find.byKey(const Key('drawing-lock')), findsOneWidget);
      await tester.tap(find.byKey(const Key('first-run-next')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('first-run-next')));
      await tester.pump();
      expect(find.byKey(const Key('drawing-band')), findsOneWidget);
    });

    testWidgets('F2 welcome says what comes next', (tester) async {
      await open(tester, replayedState());
      expect(find.text('Takes about three minutes: privacy, the chat model, the headband, then Fit.'), findsOneWidget);
    });

    testWidgets('F3 privacy points carry line icons', (tester) async {
      await open(tester, replayedState(), to: 1);
      for (final icon in [Icons.inventory_2_outlined, Icons.key_outlined, Icons.delete_outline, Icons.wifi_off_outlined]) {
        expect(tester.widget<Icon>(find.byIcon(icon)).color, inkSoft);
      }
    });

    testWidgets('F4 before a download: the size on the one filled button, Next goes on without it, the name first', (tester) async {
      await open(tester, replayedState().copyWith(model: () => offer), to: 2);
      expect(find.text('Download (2.7 GB)'), findsOneWidget);
      expect(button(tester, const Key('model-download')).filled, isTrue);
      expect(button(tester, const Key('first-run-next')).filled, isFalse); // one amber button
      expect(tester.widget<Text>(find.byKey(const Key('model-name'))).data, 'Qwen3.5 4B');
      expect(tester.widget<Text>(find.byKey(const Key('model-file'))).data, 'Qwen3.5-4B-Q4_K_M.gguf · Apache-2.0 (Qwen3.5)');
      expect(tester.getRect(find.byKey(const Key('model-name'))).top, lessThan(tester.getRect(find.byKey(const Key('model-file'))).top));
      expect(find.text('Not now'), findsNothing); // Next is the way on without a download (ux 030)
      await tester.tap(find.text('Next'));
      await tester.pump();
      expect(find.byKey(const Key('first-run-headband')), findsOneWidget);
    });

    testWidgets('F4 during a download: the bar, gigabytes, and Next goes on', (tester) async {
      final rig = await open(tester, replayedState().copyWith(model: () => ModelStatus.of(example('model'))), to: 2);
      expect(find.text('1.0 of 2.7 GB · keeps going while you continue'), findsOneWidget);
      expect(find.byType(ThinBar), findsOneWidget);
      expect(button(tester, const Key('first-run-next')).filled, isTrue);
      await tester.tap(find.byKey(const Key('first-run-next')));
      await tester.pump();
      expect(find.byKey(const Key('first-run-headband')), findsOneWidget);
      expect(rig.asked.finished, 0);
    });

    testWidgets('F4 a download that stopped offers Try again', (tester) async {
      await open(tester, replayedState().copyWith(model: () => ModelStatus.of({...example('model'), 'fetching': false, 'progress': null, 'error': 'no network'})), to: 2);
      expect(find.text('The download stopped: no network'), findsOneWidget);
      expect(find.text('Try again'), findsOneWidget);
    });

    testWidgets('F5 looking: a slow pulse, and "Skip to Fit" quiet', (tester) async {
      await open(tester, replayedState().copyWith(link: 'reconnecting'), to: 3);
      expect(find.text('Looking for the headband…'), findsOneWidget);
      expect(find.byKey(const Key('slow-pulse')), findsOneWidget);
      expect(find.byKey(const Key('not-found')), findsNothing);
      expect(button(tester, const Key('first-run-next')).label, 'Skip to Fit');
      expect(button(tester, const Key('first-run-next')).filled, isFalse);
    });

    testWidgets('F5 not found after 30 s: three things to check', (tester) async {
      await open(tester, replayedState().copyWith(link: 'reconnecting'), to: 3);
      await tester.pump(const Duration(seconds: 29));
      expect(find.byKey(const Key('not-found')), findsNothing);
      await tester.pump(const Duration(seconds: 2));
      expect(find.byKey(const Key('not-found')), findsOneWidget);
      for (final tip in headbandTips) {
        expect(find.text(tip), findsOneWidget);
      }
      expect(tester.takeException(), isNull);
    });

    testWidgets('F5 found: "Headband connected", and "Go to Fit" is the amber button', (tester) async {
      final rig = await open(tester, replayedState(), to: 3);
      expect(find.text('Headband connected'), findsOneWidget);
      expect(button(tester, const Key('first-run-next')).label, 'Go to Fit');
      expect(button(tester, const Key('first-run-next')).filled, isTrue);
      await tester.tap(find.byKey(const Key('first-run-next')));
      await tester.pump();
      expect(rig.asked.finished, 1);
    });

    testWidgets('F5 the engine still starting says so', (tester) async {
      tester.view.physicalSize = const Size(1280, 830);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(
        theme: stripTheme(),
        home: Scaffold(
          body: FirstRunPage(state: const MonitorState(), actions: const MonitorActions(), connected: false, initial: FirstRunStep.headband),
        ),
      ));
      expect(find.text('Starting the engine…'), findsOneWidget);
      expect(button(tester, const Key('first-run-next')).label, 'Skip to Fit');
    });

    for (final size in sizes) {
      testWidgets('F1-F5 no overflow on any page or state at ${size.width.toInt()}', (tester) async {
        for (final s in [
          replayedState().copyWith(model: () => offer, link: 'reconnecting'),
          replayedState().copyWith(model: () => ModelStatus.of(example('model'))),
        ]) {
          await open(tester, s, size: size);
          for (var i = 0; i < 4; i++) {
            expect(tester.takeException(), isNull);
            if (i < 3) await tester.tap(find.byKey(const Key('first-run-next')));
            await tester.pump();
          }
          await tester.pump(const Duration(seconds: 31));
          expect(tester.takeException(), isNull);
        }
      });
    }
  });

  group('Fit', () {
    MonitorState sitting(int clean) {
      var s = replayedState(contact: const {'AF7': 'noisy', 'AF8': 'noisy', 'TP9': 'good', 'TP10': 'good'});
      for (var i = 1; i <= clean; i++) {
        s = tick(s, now + i, contact: const {'AF7': 'good', 'AF8': 'good', 'TP9': 'good', 'TP10': 'good'});
      }
      return s;
    }

    testWidgets('Fi1 a forehead sensor counts "clean 4 s" up to 10, then shows the tick', (tester) async {
      await pumpView(tester, sitting(4), tab: MonitorTab.fit);
      expect(tester.widget<Text>(find.byKey(const Key('clean-AF7'))).data, 'clean 4 s');
      await pumpView(tester, sitting(10), tab: MonitorTab.fit);
      expect(find.descendant(of: find.byKey(const Key('clean-AF7')), matching: find.text('clean')), findsOneWidget);
      expect(find.descendant(of: find.byKey(const Key('clean-AF7')), matching: find.byType(GlyphMark)), findsOneWidget);
      expect(find.textContaining(' s ✓'), findsNothing);
    });

    testWidgets('Fi2 a dot ticked per blink seen on the forehead, "2 of 2 seen"', (tester) async {
      MonitorState withBlinks(List<double> times) =>
          reduceMonitor(firstSeconds(3), {...example('monitor_second'), 't': now + 4, 'blinks': times});
      await pumpView(tester, withBlinks(const []), tab: MonitorTab.fit);
      expect(tester.widget<Text>(find.byKey(const Key('blinks-seen'))).data, '0 of 2 seen');
      await pumpView(tester, withBlinks(const [now + 1.5]), tab: MonitorTab.fit);
      expect(tester.widget<Text>(find.byKey(const Key('blinks-seen'))).data, '1 of 2 seen');
      expect(find.descendant(of: find.byKey(const Key('blink-dot-0')), matching: find.byType(GlyphMark)), findsOneWidget);
      expect(find.descendant(of: find.byKey(const Key('blink-dot-1')), matching: find.byType(GlyphMark)), findsNothing);
      await pumpView(tester, withBlinks(const [now - 7, now + 1.5, now + 3]), tab: MonitorTab.fit);
      expect(tester.widget<Text>(find.byKey(const Key('blinks-seen'))).data, '2 of 2 seen');
      await pumpView(tester, withBlinks(const [now - 7]), tab: MonitorTab.fit); // older than 10 s
      expect(tester.widget<Text>(find.byKey(const Key('blinks-seen'))).data, '0 of 2 seen');
    });

    testWidgets('Fi3 once ready: "Ready" in the headline and the amber Start; no "Start anyway"', (tester) async {
      await pumpView(tester, sitting(10), tab: MonitorTab.fit);
      expect(tester.widget<Text>(find.byKey(const Key('headline'))).textSpan!.toPlainText(), startsWith('Ready.'));
      expect(button(tester, const Key('fit-start')).filled, isTrue);
      expect(find.byKey(const Key('start-anyway')), findsNothing);
    });

    testWidgets('Fi4 the sensor card hugs its list and tips', (tester) async {
      await pumpView(tester, replayedState(), tab: MonitorTab.fit);
      final tips = tester.getRect(find.text("IF IT WON'T SETTLE"));
      final usual = tester.getRect(find.text('YOUR USUAL'));
      expect(usual.top - tips.top, lessThan(140)); // the tips, the card's edge, the gap, then the next card
    });

    testWidgets('Fi5 the usual card says when this session counts', (tester) async {
      final six = Lookback.of({
        ...lookbackOf(usual: false),
        'minutes': [
          for (var i = 0; i < 7; i++) {'t': sessionStart + 60 * i, 'n_good': 52, 'values': <String, double>{}},
        ],
      });
      await pumpView(tester, replayedState(usual: false, sessions: 2).copyWith(current: () => six), tab: MonitorTab.fit);
      expect(tester.widget<Text>(find.byKey(const Key('session-counts'))).data,
          'This session counts once it has 10 clean minutes (6 so far).');
    });
  });

  group('Live › Overview', () {
    testWidgets('O1 the usual range is a band behind the track with a bracket; the fill is on top', (tester) async {
      await pumpView(tester, replayedState());
      expect(find.byKey(const Key('usual-band')), findsNWidgets(2)); // 039: alpha's share has no usual range
      expect(find.byKey(const Key('usual-bracket')), findsNWidgets(2));
      final alpha = find.ancestor(of: find.byKey(const Key('band-theta')), matching: find.byType(Row)).first;
      final stack = tester.widget<Stack>(find.descendant(of: alpha, matching: find.byType(Stack)).first);
      final keys = [for (final c in stack.children) ((c as Positioned).child.key as ValueKey?)?.value];
      expect(keys.indexOf('usual-band'), lessThan(keys.indexOf('share-fill')));
      expect(keys.indexOf('share-fill'), lessThan(keys.indexOf('usual-bracket')));
    });

    test('O2 end labels at least 12 px apart, kept in order and inside the chart; the dots stay', () {
      expect(spreadLabels([100, 104, 108]), [100, 113, 126]);
      expect(spreadLabels([108, 100]), [113, 100]); // order kept, whatever the input order
      expect(spreadLabels([195, 198], bottom: 200), [187, 200]); // pushed back up from the bottom
      expect(spreadLabels([5], top: 11), [11]);
      final ys = spreadLabels([50, 51, 52, 53]);
      for (var i = 1; i < ys.length; i++) {
        expect(ys[i] - ys[i - 1], greaterThanOrEqualTo(12));
      }
    });

    testWidgets('O3 the light row says "pulse" and "reading"; Experimental is for blood oxygen only', (tester) async {
      await pumpView(tester, replayedState());
      expect(find.text('pulse'), findsOneWidget);
      expect(tester.widget<Text>(find.byKey(const Key('word-light'))).data, 'reading');
      expect(find.text('Experimental'), findsNothing);
      expect(find.text('4 detectors'), findsNothing);
      await pumpView(tester, helloOnly());
      expect(tester.widget<Text>(find.byKey(const Key('word-light'))).data, 'no pulse');
    });

    testWidgets('O4 the head\'s caption is short', (tester) async {
      await pumpView(tester, replayedState());
      final head = tester.widget<CustomPaint>(find.byKey(const Key('head'))).painter! as dynamic;
      expect(head.note, 'Seen from above · bars show how well each sensor reads');
    });
  });

  group('Live › Signals', () {
    for (final size in sizes) {
      testWidgets('S1 the first two sentences, never cut, then the way to Learn, at ${size.width.toInt()}', (tester) async {
        await pumpView(tester, replayedState(), live: LiveView.signals, size: size);
        final alpha = noteById(replayedState().notes, 'alpha')!;
        final text = tester.widget<Text>(find.byKey(const Key('seeing-text'))).data!;
        expect(sentences(alpha.paragraphs.first).take(2).join(' '), startsWith(text));
        final p = tester.renderObject<RenderParagraph>(find.descendant(of: find.byKey(const Key('seeing-text')), matching: find.byType(RichText)));
        expect(p.didExceedMaxLines, isFalse);
        final card = tester.getRect(find.ancestor(of: find.byKey(const Key('read-more')), matching: find.byType(MCard)));
        expect(tester.getRect(find.byKey(const Key('read-more'))).bottom, lessThanOrEqualTo(card.bottom));
        expect(find.text("WHAT YOU'RE SEEING · ALPHA"), findsOneWidget);
        await tester.tap(find.byKey(const Key('read-more')));
        await tester.pump();
        expect(tester.widget<Text>(find.byKey(const Key('note-title'))).data, 'Alpha');
      });
    }

    test('S1 sentences split at a stop and a capital', () {
      expect(sentences('One thing. Two 8 to 13 Hz. 3 more? Yes.'), ['One thing.', 'Two 8 to 13 Hz.', '3 more?', 'Yes.']);
      expect(sentences('e.g. not split'), ['e.g. not split']);
    });

    test('S2 answers too close for one lane take a second; with both taken one is cut, its text kept', () {
      const style = TextStyle(fontSize: 11);
      double x(double t) => t; // one pixel a second
      final far = laneLabels(const [CheckinSeen(0, answer: 'settled'), CheckinSeen(400, answer: 'a bit restless')], x, 600, style);
      expect([for (final l in far) l.lane], [0, 0]);
      final near = laneLabels(
        const [
          CheckinSeen(0, answer: 'writing, absorbed'),
          CheckinSeen(30, answer: 'check-in'),
          CheckinSeen(60, answer: 'on task'),
          CheckinSeen(300, answer: 'settled'),
        ],
        x,
        600,
        style,
      );
      expect(near[0].lane, 1); // too close to the next dot: under its own
      expect(near[1].cut || near[1].lane == 1, isTrue);
      final cut = near.where((l) => l.cut).toList();
      for (final l in cut) {
        expect(l.text, isNotEmpty); // shown in full on hover
      }
      // never one over another in the same lane
      for (final lane in [0, 1]) {
        final ls = [for (final l in near) if (l.lane == lane) l]..sort((a, b) => a.x.compareTo(b.x));
        for (var i = 1; i < ls.length; i++) {
          expect(ls[i].x, greaterThanOrEqualTo(ls[i - 1].x + ls[i - 1].width));
        }
      }
    });

    testWidgets('S2 a cut answer shows in full on hover', (tester) async {
      final s = replayedState();
      final crowded = s.copyWith(current: () => Lookback.of({
            ...lookbackOf(),
            'checkins': [
              for (final (i, a) in const ['writing, absorbed', 'a bit restless', 'settled', 'on task'].indexed)
                {'t': sessionStart + 33 * 60 + i * 25, 'source': 'random', 'answer': a, 'text': null},
            ],
          }));
      await pumpView(tester, crowded, live: LiveView.signals);
      final tips = tester.widgetList<Tooltip>(find.descendant(of: find.byKey(const Key('session')), matching: find.byType(Tooltip)));
      expect(tips, isNotEmpty);
      expect(tips.map((t) => t.message), everyElement(isIn(['writing, absorbed', 'a bit restless', 'settled', 'on task'])));
    });

    testWidgets('S3 the heart card: decision-17 words with a usual range, beat-to-beat tagged Experimental', (tester) async {
      await pumpView(tester, replayedState(), live: LiveView.signals);
      expect(tester.widget<Text>(find.byKey(const Key('heart-word'))).data, endsWith('your usual range'));
      // 039: the swing reads high from the forehead light, so it says so and is compared with nothing
      expect(tester.widget<Text>(find.byKey(const Key('swing'))).data, 'Beat-to-beat swing 41 ms\n$swingCaveat');
      expect(tester.widget<Tier>(find.byKey(const Key('swing-tier'))).kind, TierKind.experimental);
      expect(find.textContaining('higher than usual'), findsNothing);
      await pumpView(tester, replayedState(usual: false, sessions: 2), live: LiveView.signals);
      expect(tester.widget<Text>(find.byKey(const Key('swing'))).data, 'Beat-to-beat swing 41 ms\n$swingCaveat');
      expect(find.byKey(const Key('swing-tier')), findsOneWidget);
    });

    testWidgets('S4 the session card is the timeline only', (tester) async {
      await pumpView(tester, replayedState(), live: LiveView.signals);
      final card = find.ancestor(of: find.byKey(const Key('session')), matching: find.byType(MCard));
      expect(find.descendant(of: card, matching: find.byType(MarkButtons)), findsNothing);
      expect(find.byType(MarkButtons), findsOneWidget);
    });
  });

  group('Fit › Check the signal', () {
    testWidgets('T1 the result bars fill the chart: the largest plus a fifth', (tester) async {
      final rig = Rig(replayedState());
      await rig.pump(tester, tab: MonitorTab.fit, fit: FitView.check);
      await tester.tap(find.byKey(const Key('guess-rise')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('try-start')));
      await tester.pump();
      for (var k = 1; k <= 120; k++) {
        await rig.second(tester, now + k, alpha: eyesAlpha(k));
      }
      final p = tester.widget<CustomPaint>(find.byKey(const Key('rounds'))).painter! as RoundsPainter;
      expect(p.top, closeTo(.4 * 1.2, 1e-9));
    });

    testWidgets('T2 "What else could explain it" waits for step 4', (tester) async {
      final rig = Rig(replayedState());
      await rig.pump(tester, tab: MonitorTab.fit, fit: FitView.check);
      expect(find.text('WHAT ELSE COULD EXPLAIN IT'), findsNothing);
      expect(find.text('Shown in step 4.'), findsNothing);
    });

    testWidgets('T3 each experiment its duration; done today, ticked, kept across tabs', (tester) async {
      final rig = Rig(replayedState());
      await rig.pump(tester, tab: MonitorTab.fit, fit: FitView.check);
      for (final e in listed) {
        expect(experiments[e]!.meta, matches(RegExp(r'^\d.* min · ')), reason: experiments[e]!.title);
      }
      await tester.tap(find.byKey(const Key('experiment-heart')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('guess-yes')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('try-start')));
      await tester.pump();
      for (var k = 1; k <= 31; k++) {
        await rig.second(tester, now + k);
      }
      await tester.enterText(find.byKey(const Key('heart-count')), '30');
      await tester.pump();
      await tester.tap(find.byKey(const Key('heart-see')));
      await tester.pump();
      await tester.tap(find.text('What else could explain it ›'));
      await tester.pump();
      await tester.tap(find.byKey(const Key('try-done')));
      await tester.pump();
      expect(find.byKey(const Key('done-today-heart')), findsOneWidget);
      await tester.tap(find.text('Learn'));
      await tester.pump();
      await tester.tap(find.byKey(const Key('tab-Fit')).first);
      await tester.pump();
      await tester.tap(find.byKey(const Key('tab-Check the signal')));
      await tester.pump();
      expect(find.byKey(const Key('done-today-heart')), findsOneWidget);
      expect(find.byKey(const Key('done-today-eyes')), findsNothing);
    });

    testWidgets('eyes: the guess comes after "often small, or none"; a flat result is a common answer', (tester) async {
      final rig = Rig(replayedState());
      await rig.pump(tester, tab: MonitorTab.fit, fit: FitView.check);
      expect(find.text('2 min · the best-known rhythm'), findsOneWidget);
      expect(find.textContaining('everyone'), findsNothing);
      expect(tester.getRect(find.byKey(const Key('eyes-small'))).top, lessThan(tester.getRect(find.byKey(const Key('guess-rise'))).top));
      await tester.tap(find.byKey(const Key('guess-rise')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('try-start')));
      await tester.pump();
      for (var k = 1; k <= 120; k++) {
        await rig.second(tester, now + k, alpha: .25); // no rise at all
      }
      expect(tester.widget<Text>(find.byKey(const Key('eyes-summary'))).data, 'Alpha share was higher with eyes closed in 0 of 3 rounds.');
      expect(tester.widget<Text>(find.byKey(const Key('eyes-common'))).data, eyesCommon(roundsOf((tester.widget<CustomPaint>(find.byKey(const Key('rounds'))).painter! as RoundsPainter).run)));
      expect(find.textContaining('the rise is strongest at the back of the head'), findsOneWidget);
      for (final word in ['fail', 'wrong', 'you are', 'you were']) {
        expect(find.textContaining(word), findsNothing, reason: word);
      }
    });
  });

  group('Look back', () {
    testWidgets('B1 previous and next beside the date; next off on the newest', (tester) async {
      var back = 0;
      await pumpView(tester, replayedState().copyWith(shown: () => Lookback.of(lookbackOf(ended: now))),
          tab: MonitorTab.lookBack, onPrevious: () => back++, lookback: LookbackView.session);
      final date = tester.getRect(find.textContaining('NOVEMBER'));
      final previous = tester.getRect(find.byKey(const Key('previous')));
      expect((previous.center.dy - date.center.dy).abs(), lessThan(6));
      expect(previous.left, greaterThan(date.right));
      expect(tester.widget<MButton>(find.byKey(const Key('next'))).onPressed, isNull);
      await tester.tap(find.byKey(const Key('previous')));
      expect(back, 1);
    });

    test('B2 the heart and alpha rows give their scale', () {
      expect(rowRange('hr_bpm', (58.2, 71.6)), '58–72 bpm');
      expect(rowRange('alpha_share', (.153, .31)), '15–31%');
    });

    testWidgets('B3 the time-compared bars have their key; B4 one Hypothesis chip per pattern', (tester) async {
      await pumpView(
        tester,
        replayedState().copyWith(shown: () => Lookback.of(lookbackOf(ended: now)), patterns: () => Patterns.of(example('patterns'))),
        tab: MonitorTab.lookBack,
        lookback: LookbackView.session,
      );
      expect(find.byKey(const Key('compared-key')), findsOneWidget);
      for (final w in ['below', 'within', 'above']) {
        expect(find.descendant(of: find.byKey(const Key('compared-key')), matching: find.text(w)), findsOneWidget);
      }
      expect(find.text('Hypothesis'), findsOneWidget);
    });
  });

  group('Learn', () {
    test('Le1 where each measure comes from, in words', () {
      Note n(List<String> s) => Note(id: 'x', title: 'X', tier: '', series: s);
      expect(seriesLine(n(['alpha_share', 'af7_alpha_share', 'af8_alpha_share'])), 'Both forehead sensors · left forehead · right forehead');
      expect(seriesLine(n(['hr_bpm'])), 'Heart (from the light)');
      expect(seriesLine(n(['hbo', 'hbr'])), 'The light on the forehead');
      for (final note in notesOf(example('notes'))) {
        expect(seriesLine(note), isNot(contains('_')), reason: note.id);
      }
    });

    testWidgets('Le1 no series ids in the list or the note; Le2 long titles take two lines', (tester) async {
      await Rig(replayedState()).pump(tester, tab: MonitorTab.learn);
      for (final t in tester.widgetList<Text>(find.byType(Text))) {
        expect(t.data ?? '', isNot(matches(RegExp(r'\b[a-z0-9]+_[a-z_]+\b'))), reason: t.data);
      }
      final title = tester.widget<Text>(find.text('What the headband cannot tell'));
      expect(title.maxLines, 2);
      expect(title.overflow, isNull);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Le3 a measure ends in "See it live ›", alpha also in "Check it ›"', (tester) async {
      await Rig(replayedState()).pump(tester, tab: MonitorTab.learn);
      expect(find.byKey(const Key('see-live')), findsOneWidget);
      await tester.tap(find.byKey(const Key('see-live')));
      await tester.pump();
      expect(find.byKey(const Key('forehead')), findsOneWidget); // Live › Signals
      await tester.tap(find.text('Learn'));
      await tester.pump();
      await tester.tap(find.byKey(const Key('check-it')));
      await tester.pump();
      expect(find.text('EYES CLOSED VS OPEN · WELL ESTABLISHED'), findsOneWidget);
    });

    testWidgets('Le3 heartbeat counting and artefacts lead to their experiments', (tester) async {
      for (final (note, cap) in const [
        ('note-heartbeat-counting', 'COUNT YOUR HEARTBEAT · WELL ESTABLISHED'),
        ('note-not-your-brain', 'EYES, JAW AND MOVEMENT · WELL ESTABLISHED'),
      ]) {
        await tester.pumpWidget(const SizedBox());
        await Rig(replayedState()).pump(tester, tab: MonitorTab.learn);
        await tester.scrollUntilVisible(find.byKey(Key(note)), 120, scrollable: find.descendant(of: find.byType(ListView), matching: find.byType(Scrollable)).first);
        await tester.tap(find.byKey(Key(note)));
        await tester.pump();
        expect(find.byKey(const Key('see-live')), findsNothing);
        await tester.tap(find.byKey(const Key('check-it')));
        await tester.pump();
        expect(find.text(cap), findsOneWidget);
      }
    });
  });

  group('Settings', () {
    MonitorState withModels() => replayedState().copyWith(
          model: () => ModelStatus.of({
            ...example('model'),
            'installed': 'Qwen_Qwen3-4B-Instruct-2507-Q4_K_M.gguf',
            'fetching': false,
            'progress': null,
            'own': ['Qwen_Qwen3-4B-Instruct-2507-Q4_K_M.gguf', 'my-own-model.Q4_K_M.gguf'],
          }),
        );

    Future<Rig> openSettings(WidgetTester tester, MonitorState s) async {
      final rig = Rig(s);
      await rig.pump(tester);
      await tester.tap(find.byKey(const Key('settings')));
      await tester.pump();
      return rig;
    }

    testWidgets('Se1 friendly model names, the files small; the models folder opens', (tester) async {
      final rig = await openSettings(tester, withModels());
      expect(tester.widget<Text>(find.byKey(const Key('model-installed'))).data, 'In use: Qwen3 4B Instruct 2507');
      expect(tester.widget<Text>(find.byKey(const Key('model-offer'))).data, startsWith('Recommended: Qwen3.5 4B · about 2.7 GB'));
      expect(tester.widget<Text>(find.byKey(const Key('own-my-own-model.Q4_K_M.gguf'))).data, 'my own model');
      await tester.tap(find.byKey(const Key('open-models')));
      expect(rig.asked.opened, [r'C:\Users\a\AppData\Local\mufuse\Models\llm']);
    });

    testWidgets('Se2 after Export: the folder and "Open folder"', (tester) async {
      final rig = await openSettings(tester, withModels());
      expect(find.byKey(const Key('open-export')), findsNothing);
      await tester.ensureVisible(find.byKey(const Key('export')));
      await tester.tap(find.byKey(const Key('export')));
      await tester.pump();
      await tester.pump();
      await tester.ensureVisible(find.byKey(const Key('open-export')));
      await tester.tap(find.byKey(const Key('open-export')));
      expect(rig.asked.opened, [r'C:\Users\a\Documents\MuFuse export 2026-11-29 12-00']);
    });

    testWidgets('Se3 the confirm: Cancel holds the focus, "Delete everything" is an ink outline', (tester) async {
      final rig = await openSettings(tester, withModels());
      await tester.ensureVisible(find.byKey(const Key('delete-everything')));
      await tester.pumpAndSettle();
      expect(button(tester, const Key('delete-everything')).filled, isFalse);
      await tester.tap(find.byKey(const Key('delete-everything')));
      await tester.pumpAndSettle();
      final confirm = button(tester, const Key('confirm-delete'));
      expect(confirm.filled, isFalse);
      expect(confirm.strong, isTrue);
      final cancel = find.descendant(of: find.byKey(const Key('cancel-delete')), matching: find.byType(TextButton));
      expect(Focus.of(tester.element(find.descendant(of: cancel, matching: find.text('Cancel')))).hasPrimaryFocus, isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter); // Enter keeps everything
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('confirm-delete')), findsNothing);
      expect(rig.asked.forgets, 0);
    });
  });
}
