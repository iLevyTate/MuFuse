// Renders each monitor screen from the replayed session into build/screens/*.png, with the real
// fonts, so a reviewer can put them beside specs/015-brain-monitor/mockups/. Not a golden test:
// nothing is compared, the pictures are only written.

import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mufuse_strip/src/controller.dart';
import 'package:mufuse_strip/src/monitor_parts.dart';
import 'package:mufuse_strip/src/monitor_state.dart';
import 'package:mufuse_strip/src/monitor_view.dart';
import 'package:mufuse_strip/src/serve_file.dart';
import 'package:mufuse_strip/src/strip_view.dart';

import 'examples.dart';
import 'fonts.dart';
import 'monitor_fixture.dart';
import 'monitor_rig.dart';

/// A replayed engine for the strip: messages handed over one by one.
class FakeLink implements EngineLink {
  final messages = StreamController<Map<String, dynamic>>();

  @override
  Stream<Map<String, dynamic>> events() => messages.stream;

  @override
  Future<Map<String, dynamic>> command(Map<String, Object?> body) async => {'v': 1, 'type': 'ok'};

  @override
  void close() {}
}

/// A replayed engine for the strip that keeps a note, with the crisis reply when asked for.
class NoteLink extends FakeLink {
  NoteLink({this.crisis = false});
  final bool crisis;

  @override
  Future<Map<String, dynamic>> command(Map<String, Object?> body) async => {
        'v': 1,
        'type': 'ok',
        if (crisis && body['type'] == 'journal_add')
          'crisis': "It sounds like things are very hard right now, and I'm glad you said it. MuFuse can't help "
              'with this, but people can, right now:\n- In the United States: call or text 988 (Suicide & Crisis '
              'Lifeline), any time.\n- If there is immediate danger: call 911.\n- Anywhere else: findahelpline.com '
              "lists free, confidential lines by country.\nIf you can, tell someone near you how you're doing.",
      };
}

/// Writes what `boundary` shows now to build/screens/`name`.png.
Future<void> capture(WidgetTester tester, GlobalKey boundary, String name) async {
  // the renders (020) decode off the test clock: wait for every one on screen, then draw again
  final images = find.byType(Image).evaluate().toList();
  await tester.runAsync(() async {
    for (final e in images) {
      await precacheImage((e.widget as Image).image, e);
    }
  });
  await tester.pump(const Duration(milliseconds: 400)); // buttons that changed finish their colour change
  expect(tester.takeException(), isNull);
  await tester.runAsync(() async {
    final render = boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await render.toImage();
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    final file = File('build/screens/$name.png')..createSync(recursive: true);
    file.writeAsBytesSync(png!.buffer.asUint8List());
  });
}

Future<void> shoot(
  WidgetTester tester,
  String name,
  MonitorState state,
  MonitorTab tab, {
  LiveView live = LiveView.overview,
  Size size = const Size(1280, 830),
  bool engineRunning = true,
  Future<void> Function(WidgetTester tester)? before, // taps to make before the picture
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final boundary = GlobalKey();
  await tester.pumpWidget(MaterialApp(
    theme: stripTheme(),
    home: RepaintBoundary(
      key: boundary,
      child: MonitorView(state: state, engineRunning: engineRunning, tab: tab, live: live, onMark: (_) async => null),
    ),
  ));
  await tester.pump();
  if (before != null) {
    await before(tester);
    await tester.pump();
  }
  await capture(tester, boundary, name);
}

Future<void> _map(WidgetTester tester) =>
    tester.tap(find.descendant(of: find.byKey(const Key('map-switch')), matching: find.text('Map')));

void main() {
  setUpAll(loadFonts);
  _cardScreens();

  final state = replayedState().copyWith(
    shown: () => Lookback.of(lookbackOf(ended: now)),
    patterns: () => Patterns.of(example('patterns')),
  );
  final fitting = replayedState(sessions: 2, usual: false, contact: const {'AF7': 'good', 'AF8': 'noisy', 'TP9': 'good', 'TP10': 'settling'});
  final ready = replayedState(sessions: 2, usual: false, gap: false); // both forehead sensors clean for 10 s
  // the engine there but nothing from the headband yet, and no engine at all (ux pass G5)
  final waiting = reduceMonitor(const MonitorState(), example('hello'));

  testWidgets('live overview', (t) => shoot(t, 'live-overview', state, MonitorTab.live));
  testWidgets('live overview, brain map', (t) => shoot(t, 'live-overview-map', state, MonitorTab.live, before: _map));
  testWidgets('live overview, brain map at 1024', (t) => shoot(t, 'live-overview-map-1024', state, MonitorTab.live, before: _map, size: const Size(1024, 768)));
  testWidgets('fit, ready', (t) => shoot(t, 'fit-ready', ready, MonitorTab.fit));
  testWidgets('fit at 1024, ready', (t) => shoot(t, 'fit-ready-1024', ready, MonitorTab.fit, size: const Size(1024, 768)));
  testWidgets('live overview, waiting', (t) => shoot(t, 'live-overview-waiting', waiting, MonitorTab.live));
  testWidgets('live signals, waiting', (t) => shoot(t, 'live-signals-waiting', waiting, MonitorTab.live, live: LiveView.signals));
  testWidgets('fit, waiting', (t) => shoot(t, 'fit-waiting', waiting, MonitorTab.fit));
  testWidgets('live signals, no engine', (t) => shoot(t, 'live-signals-no-engine', const MonitorState(), MonitorTab.live, live: LiveView.signals, engineRunning: false));
  testWidgets('live signals', (t) => shoot(t, 'live-signals', state, MonitorTab.live, live: LiveView.signals));
  testWidgets('fit', (t) => shoot(t, 'fit', fitting, MonitorTab.fit));
  testWidgets('look back', (t) => shoot(t, 'look-back', state, MonitorTab.lookBack));
  testWidgets('learn', (t) => shoot(t, 'learn', state, MonitorTab.learn));
  testWidgets('live overview at 1024', (t) => shoot(t, 'live-overview-1024', state, MonitorTab.live, size: const Size(1024, 768)));
  testWidgets('live signals at 1024', (t) => shoot(t, 'live-signals-1024', state, MonitorTab.live, live: LiveView.signals, size: const Size(1024, 768)));
  testWidgets('fit at 1024', (t) => shoot(t, 'fit-1024', fitting, MonitorTab.fit, size: const Size(1024, 768)));
  testWidgets('look back at 1024', (t) => shoot(t, 'look-back-1024', state, MonitorTab.lookBack, size: const Size(1024, 768)));
  testWidgets('learn at 1024', (t) => shoot(t, 'learn-1024', state, MonitorTab.learn, size: const Size(1024, 768)));

  for (final (size, suffix) in const [(Size(1280, 830), ''), (Size(1024, 768), '-1024')]) {
    testWidgets('try it: eyes closed vs open, mid-round and its result$suffix', (tester) async {
      final boundary = GlobalKey();
      final rig = Rig(replayedState());
      await rig.pump(tester, tab: MonitorTab.fit, fit: FitView.check, size: size, boundary: boundary);
      await tester.tap(find.byKey(const Key('guess-rise')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('try-start')));
      await tester.pump();
      for (var k = 1; k <= 120; k++) {
        await rig.second(tester, now + k, alpha: eyesAlpha(k));
        if (k == 66) await capture(tester, boundary, 'check-eyes$suffix'); // round 2, eyes closed
      }
      await capture(tester, boundary, 'check-eyes-result$suffix');
    });

    testWidgets('try it: eyes closed vs open, the guess and a result with no rise$suffix', (tester) async {
      final boundary = GlobalKey();
      final rig = Rig(replayedState());
      await rig.pump(tester, tab: MonitorTab.fit, fit: FitView.check, size: size, boundary: boundary);
      await capture(tester, boundary, 'check-eyes-predict$suffix');
      await tester.tap(find.byKey(const Key('guess-rise')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('try-start')));
      await tester.pump();
      for (var k = 1; k <= 120; k++) {
        await rig.second(tester, now + k, alpha: k > 20 && k <= 40 ? .27 : .25); // round 1 only
      }
      await capture(tester, boundary, 'check-eyes-small-result$suffix');
    });

    testWidgets('first run: every page, the model before and during its download$suffix', (tester) async {
      final boundary = GlobalKey();
      final offer = ModelStatus.of({...example('model'), 'fetching': false, 'progress': null});
      final rig = Rig(replayedState().copyWith(model: () => offer), firstRun: true);
      await rig.pump(tester, size: size, boundary: boundary);
      await capture(tester, boundary, 'first-run-welcome$suffix');
      await tester.tap(find.byKey(const Key('first-run-next')));
      await tester.pump();
      await capture(tester, boundary, 'first-run-privacy$suffix');
      await tester.tap(find.byKey(const Key('first-run-next')));
      await tester.pump();
      await capture(tester, boundary, 'first-run-model$suffix');
      rig.state.value = rig.state.value.copyWith(model: () => ModelStatus.of(example('model')));
      await tester.pump();
      await capture(tester, boundary, 'first-run-model-downloading$suffix');
      await tester.tap(find.byKey(const Key('first-run-next')));
      await tester.pump();
      await capture(tester, boundary, 'first-run-headband$suffix'); // found
    });

    testWidgets('first run: the headband looked for, then not found$suffix', (tester) async {
      final boundary = GlobalKey();
      final rig = Rig(replayedState().copyWith(link: 'reconnecting'), firstRun: true);
      await rig.pump(tester, size: size, boundary: boundary);
      for (var i = 0; i < 3; i++) {
        await tester.tap(find.byKey(const Key('first-run-next')));
        await tester.pump();
      }
      await capture(tester, boundary, 'first-run-headband-looking$suffix');
      await tester.pump(const Duration(seconds: 31));
      await capture(tester, boundary, 'first-run-headband-not-found$suffix');
    });

    testWidgets('settings$suffix', (tester) async {
      final boundary = GlobalKey();
      final model = {...example('model'), 'own': ['Qwen_Qwen3-4B-Instruct-2507-Q4_K_M.gguf', 'my-own-model.Q4_K_M.gguf']};
      final rig = Rig(replayedState().copyWith(model: () => ModelStatus.of(model)));
      await rig.pump(tester, size: size, boundary: boundary);
      await tester.tap(find.byKey(const Key('settings')));
      await tester.pump();
      await capture(tester, boundary, 'settings$suffix');
      await tester.ensureVisible(find.byKey(const Key('delete-everything')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('delete-everything')));
      await tester.pumpAndSettle();
      await capture(tester, boundary, 'settings-delete$suffix'); // the confirm, over the window
    });
  }

  // 018 part b and 019 part b: the ears on screen, the journal and the Day
  for (final (size, suffix) in const [(Size(1280, 830), ''), (Size(1024, 768), '-1024')]) {
    final withDay = state.copyWith(day: () => Day.of(dayOf()));

    testWidgets('look back: the day$suffix', (t) => shoot(t, 'look-back-day$suffix', withDay, MonitorTab.lookBack, size: size));

    testWidgets('look back: the day with a note open$suffix', (tester) async {
      final boundary = GlobalKey();
      await Rig(withDay).pump(tester, tab: MonitorTab.lookBack, size: size, boundary: boundary, today: '2023-11-14');
      await tester.tap(find.byKey(const Key('note-flag-1')));
      await tester.pump();
      await capture(tester, boundary, 'look-back-day-note$suffix');
      await tester.tap(find.descendant(of: find.byKey(const Key('day-rhythms')), matching: find.text('Behind the ears')));
      await tester.tap(find.byKey(const Key('note-card-close')));
      await tester.pump();
      await capture(tester, boundary, 'look-back-day-ears$suffix');
    });

    testWidgets('look back: an empty day$suffix', (t) => shoot(
          t,
          'look-back-day-empty$suffix',
          state.copyWith(day: () => Day.of({'date': '2023-11-15', 'start': dayStart + 86400, 'end': dayStart + 2 * 86400, 'previous': '2023-11-14', 'next': '2023-11-16'})),
          MonitorTab.lookBack,
          size: size,
        ));

    testWidgets('write a note$suffix', (tester) async {
      final boundary = GlobalKey();
      final rig = Rig(replayedState())..crisis = 'It sounds like things are very hard right now, and I\'m glad you said it. MuFuse can\'t help '
          'with this, but people can, right now:\n- In the United States: call or text 988 (Suicide & Crisis Lifeline), any time.\n'
          '- If there is immediate danger: call 911.\n- Anywhere else: findahelpline.com lists free, confidential lines by country.\n'
          "If you can, tell someone near you how you're doing.";
      await rig.pump(tester, size: size, boundary: boundary);
      await tester.tap(find.byKey(const Key('write-note')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('tag:planning')));
      await tester.enterText(find.byKey(const Key('note-field')), 'Coffee, then straight into the planning call.');
      await tester.pump();
      await capture(tester, boundary, 'write-note$suffix');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      await capture(tester, boundary, 'write-note-crisis$suffix');
    });

    testWidgets('live overview, the ears$suffix', (tester) async {
      final boundary = GlobalKey();
      await Rig(replayedState()).pump(tester, size: size, boundary: boundary);
      await tester.tap(find.descendant(of: find.byKey(const Key('rhythms-sensors')), matching: find.text('Behind the ears')));
      await tester.pump();
      await capture(tester, boundary, 'live-overview-ears$suffix');
    });

    testWidgets('live signals, the ears$suffix', (tester) async {
      final boundary = GlobalKey();
      await Rig(replayedState()).pump(tester, live: LiveView.signals, size: size, boundary: boundary);
      await tester.tap(find.descendant(of: find.byKey(const Key('lines-sensors')), matching: find.text('Behind the ears')));
      await tester.pump();
      await capture(tester, boundary, 'live-signals-ears$suffix');
    });

    // 023 part b: every measure, live and on the Day
    testWidgets('live, all data$suffix', (tester) async {
      final boundary = GlobalKey();
      await Rig(replayedState()).pump(tester, live: LiveView.allData, size: size, boundary: boundary);
      await capture(tester, boundary, 'live-all-data$suffix');
      await tester.drag(find.byKey(const Key('all-data')), const Offset(0, -3000));
      await tester.pump();
      await capture(tester, boundary, 'live-all-data-end$suffix'); // scrolled to the bottom
    });

    testWidgets('look back: the day, one measure shown$suffix', (tester) async {
      final boundary = GlobalKey();
      await Rig(withDay).pump(tester, tab: MonitorTab.lookBack, size: size, boundary: boundary, today: '2023-11-14');
      await tester.tap(find.byKey(const Key('day-show')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('show-group-Blood oxygen')));
      await tester.pumpAndSettle();
      await capture(tester, boundary, 'look-back-day-show-menu$suffix');
      await tester.tap(find.byKey(const Key('show-hbr_far')));
      await tester.pumpAndSettle();
      await capture(tester, boundary, 'look-back-day-show$suffix');
    });

    testWidgets('fit, the ears reading$suffix', (t) => shoot(
          t,
          'fit-ears$suffix',
          replayedState(contact: const {'AF7': 'good', 'AF8': 'good', 'TP9': 'good', 'TP10': 'good'}, gap: false),
          MonitorTab.fit,
          size: size,
        ));

    testWidgets('try it: eyes closed vs open with the ears$suffix', (tester) async {
      final boundary = GlobalKey();
      final rig = Rig(replayedState());
      await rig.pump(tester, tab: MonitorTab.fit, fit: FitView.check, size: size, boundary: boundary);
      await tester.tap(find.byKey(const Key('guess-rise')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('try-start')));
      await tester.pump();
      for (var k = 1; k <= 120; k++) {
        await rig.second(tester, now + k, alpha: eyesAlpha(k), earsAlpha: earsEyesAlpha(k));
      }
      await capture(tester, boundary, 'check-eyes-result-ears$suffix');
    });
  }

  for (final crisis in [false, true]) {
    testWidgets('the strip writing a note${crisis ? ', crisis words' : ''}', (tester) async {
      tester.view.physicalSize = const Size(824, 400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final link = NoteLink(crisis: crisis);
      final c = StripController(find: () async => const ServeInfo(port: 1, token: 't', version: 1), connect: (_) => link);
      unawaited(c.run());
      final boundary = GlobalKey();
      await tester.pumpWidget(MaterialApp(
        theme: stripTheme(),
        home: Align(
          alignment: Alignment.topCenter,
          child: RepaintBoundary(
            key: boundary,
            child: ListenableBuilder(
              listenable: c,
              builder: (_, _) => StripView(
                state: c.state,
                engineRunning: c.engineRunning,
                onCheckIn: () {},
                onMark: () async => null,
                onSnooze: () {},
                onAnswer: (_, _, _) {},
                onMonitor: () {},
                writing: c.writing,
                onWrite: c.toggleWrite,
                onSaveNote: c.writeNote,
              ),
            ),
          ),
        ),
      ));
      link.messages
        ..add(example('hello'))
        ..add({...example('status'), 'sensors': {'AF7': 'good', 'AF8': 'good'}, 'elapsed': 1265.0, 'line': 'alpha higher than your last half hour'});
      await tester.pump();
      await tester.pump();
      await tester.tap(find.byKey(const Key('write')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('tag:on task')));
      await tester.enterText(find.byKey(const Key('note-field')), crisis ? 'I want to disappear' : 'Back from lunch, the call ran long.');
      await tester.pump();
      if (crisis) {
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.pump();
      }
      await capture(tester, boundary, crisis ? 'strip-write-crisis' : 'strip-write');
      c.dispose();
      await link.messages.close();
      await tester.pump();
    });
  }

  testWidgets('the strip with a change prompt', (tester) async {
    tester.view.physicalSize = const Size(824, 400); // the strip takes its content's height (window_fit.dart)
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final link = FakeLink();
    final c = StripController(find: () async => const ServeInfo(port: 1, token: 't', version: 1), connect: (_) => link);
    unawaited(c.run());
    final boundary = GlobalKey();
    await tester.pumpWidget(MaterialApp(
      theme: stripTheme(),
      home: Align(
        alignment: Alignment.topCenter,
        child: RepaintBoundary(
          key: boundary,
          child: ListenableBuilder(
            listenable: c,
            builder: (_, _) => StripView(
              state: c.state,
              engineRunning: c.engineRunning,
              onCheckIn: () {},
              onMark: () async => null,
              onSnooze: () {},
              onAnswer: (_, _, _) {},
              onTone: (_) {},
              onNotNow: () {},
            ),
          ),
        ),
      ),
    ));
    link.messages
      ..add(example('hello'))
      ..add({...example('status'), 'sensors': {'AF7': 'good', 'AF8': 'good'}, 'elapsed': 1265.0, 'line': 'alpha higher than your last half hour'})
      ..add({
        ...example('checkin'),
        'source': 'shift',
        'prompt': "Alpha has been higher than your last half hour for the last 15 seconds. What's going on?",
      });
    await tester.pump();
    await tester.pump();
    await capture(tester, boundary, 'strip-prompt');
    c.dispose();
    await link.messages.close();
    await tester.pump();
  });
}

void _cardScreens() {
  testWidgets('the strip chat with a card (034)', (tester) async {
    tester.view.physicalSize = const Size(1040, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final link = FakeLink();
    final c = StripController(find: () async => const ServeInfo(port: 1, token: 't', version: 1), connect: (_) => link);
    unawaited(c.run());
    final boundary = GlobalKey();
    await tester.pumpWidget(MaterialApp(
      theme: stripTheme(),
      home: Align(
        alignment: Alignment.topCenter,
        child: RepaintBoundary(
          key: boundary,
          child: ListenableBuilder(
            listenable: c,
            builder: (_, _) => StripView(
              state: c.state,
              engineRunning: c.engineRunning,
              onCheckIn: () {},
              onMark: () async => null,
              onSnooze: () {},
              onAnswer: (_, _, _) {},
              chatOpen: c.chatOpen,
              onChat: c.toggleChat,
              onAsk: c.ask,
              onCardAction: c.cardAction,
            ),
          ),
        ),
      ),
    ));
    link.messages
      ..add(example('hello'))
      ..add({...example('status'), 'sensors': {'AF7': 'good', 'AF8': 'good'}, 'elapsed': 1265.0, 'line': 'alpha higher than your last half hour'})
      ..add({...example('chat'), 'role': 'you', 'text': 'What changed just now?'})
      ..add({
        ...example('chat'),
        'text': 'Against your own baseline right now: alpha a little higher, heart rate steady. Both forehead sensors read well, '
            'so this is a fair reading. Does that fit anything you noticed just then?',
        'source': 'model',
      })
      ..add(example('a2ui'));
    await tester.pump();
    await tester.pump();
    c.toggleChat();
    await tester.pump();
    await capture(tester, boundary, 'strip-card');
    c.dispose();
    await link.messages.close();
    await tester.pump();
  });
}
