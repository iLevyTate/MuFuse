// Renders each monitor screen from the replayed session into build/screens/*.png, with the real
// fonts, so a reviewer can put them beside specs/015-brain-monitor/mockups/. Not a golden test:
// nothing is compared, the pictures are only written.

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mufuse_strip/src/monitor_parts.dart';
import 'package:mufuse_strip/src/monitor_state.dart';
import 'package:mufuse_strip/src/monitor_view.dart';
import 'package:mufuse_strip/src/theme.dart';

import 'fonts.dart';
import 'monitor_fixture.dart';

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
  expect(tester.takeException(), isNull);
  await tester.runAsync(() async {
    final render = boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await render.toImage();
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    final file = File('build/screens/$name.png')..createSync(recursive: true);
    file.writeAsBytesSync(png!.buffer.asUint8List());
  });
}

void main() {
  setUpAll(loadFonts);

  final state = replayedState().copyWith(shown: () => Lookback.of(lookbackOf(ended: now)));
  final fitting = replayedState(sessions: 2, usual: false, contact: const {'AF7': 'good', 'AF8': 'noisy', 'TP9': 'good', 'TP10': 'settling'});

  testWidgets('live overview', (t) => shoot(t, 'live-overview', state, MonitorTab.live));
  testWidgets('live signals', (t) => shoot(t, 'live-signals', state, MonitorTab.live, live: LiveView.signals));
  testWidgets('fit', (t) => shoot(t, 'fit', fitting, MonitorTab.fit));
  testWidgets('look back', (t) => shoot(t, 'look-back', state, MonitorTab.lookBack));
  testWidgets('live overview at 1024', (t) => shoot(t, 'live-overview-1024', state, MonitorTab.live, size: const Size(1024, 768)));
  testWidgets('live signals at 1024', (t) => shoot(t, 'live-signals-1024', state, MonitorTab.live, live: LiveView.signals, size: const Size(1024, 768)));
  testWidgets('fit at 1024', (t) => shoot(t, 'fit-1024', fitting, MonitorTab.fit, size: const Size(1024, 768)));
  testWidgets('look back at 1024', (t) => shoot(t, 'look-back-1024', state, MonitorTab.lookBack, size: const Size(1024, 768)));
}
