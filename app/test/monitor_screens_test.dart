// Renders each monitor screen from the replayed session into build/screens/*.png, with the real
// fonts, so a reviewer can put them beside specs/015-brain-monitor/mockups/. Not a golden test:
// nothing is compared, the pictures are only written.

import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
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

/// Writes what `boundary` shows now to build/screens/`name`.png.
Future<void> capture(WidgetTester tester, GlobalKey boundary, String name) async {
  expect(tester.takeException(), isNull);
  await tester.runAsync(() async {
    final render = boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await render.toImage();
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    final file = File('build/screens/$name.png')..createSync(recursive: true);
    file.writeAsBytesSync(png!.buffer.asUint8List());
  });
}

Future<void> shoot(WidgetTester tester, String name, MonitorState state, MonitorTab tab, {LiveView live = LiveView.overview, Size size = const Size(1280, 830)}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final boundary = GlobalKey();
  await tester.pumpWidget(MaterialApp(
    theme: stripTheme(),
    home: RepaintBoundary(
      key: boundary,
      child: MonitorView(state: state, engineRunning: true, tab: tab, live: live, onMark: (_) async => null),
    ),
  ));
  await tester.pump();
  await capture(tester, boundary, name);
}

void main() {
  setUpAll(loadFonts);

  final state = replayedState().copyWith(
    shown: () => Lookback.of(lookbackOf(ended: now)),
    patterns: () => Patterns.of(example('patterns')),
  );
  final fitting = replayedState(sessions: 2, usual: false, contact: const {'AF7': 'good', 'AF8': 'noisy', 'TP9': 'good', 'TP10': 'settling'});

  testWidgets('live overview', (t) => shoot(t, 'live-overview', state, MonitorTab.live));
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
      await rig.pump(tester, tab: MonitorTab.tryIt, size: size, boundary: boundary);
      await tester.tap(find.byKey(const Key('guess-rise')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('try-start')));
      await tester.pump();
      for (var k = 1; k <= 120; k++) {
        await rig.second(tester, now + k, alpha: eyesAlpha(k));
        if (k == 66) await capture(tester, boundary, 'try-it-eyes$suffix'); // round 2, eyes closed
      }
      await capture(tester, boundary, 'try-it-eyes-result$suffix');
    });

    testWidgets('first run: the chat model downloading$suffix', (tester) async {
      final boundary = GlobalKey();
      final rig = Rig(replayedState().copyWith(model: () => ModelStatus.of(example('model'))), firstRun: true);
      await rig.pump(tester, size: size, boundary: boundary);
      await capture(tester, boundary, 'first-run-welcome$suffix');
      await tester.tap(find.byKey(const Key('first-run-next')));
      await tester.pump();
      await capture(tester, boundary, 'first-run-privacy$suffix');
      await tester.tap(find.byKey(const Key('first-run-next')));
      await tester.pump();
      await capture(tester, boundary, 'first-run-model$suffix');
      await tester.tap(find.byKey(const Key('first-run-next')));
      await tester.pump();
      await capture(tester, boundary, 'first-run-headband$suffix');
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
