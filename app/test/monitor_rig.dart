// The monitor window under test, its state changed second by second as the engine would change
// it, with every action it asks for recorded. Used by the window tests and the screenshots.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mufuse_strip/src/monitor_parts.dart';
import 'package:mufuse_strip/src/monitor_state.dart';
import 'package:mufuse_strip/src/monitor_view.dart';
import 'package:mufuse_strip/src/theme.dart';

import 'examples.dart';
import 'monitor_fixture.dart';

/// What the window asked for.
class Asked {
  var chimes = 0, finished = 0, shown = 0, forgets = 0, fetches = 0, exports = 0;
  final tones = <bool>[];
  final watching = <bool>[];
  final used = <String>[];
  final opened = <String>[]; // folders opened in the file manager
  final breathe = <Map<String, Object?>>[]; // breathe_measure bodies
}

class Rig {
  Rig(MonitorState s, {bool firstRun = false}) : state = ValueNotifier(s), firstRun = ValueNotifier(firstRun);
  final ValueNotifier<MonitorState> state;
  final ValueNotifier<bool> firstRun;
  final asked = Asked();
  String? exportError;
  String? breatheError;
  Map<String, dynamic> breatheReply = example('breathe'); // the engine's answer to breathe_measure

  MonitorActions get actions => MonitorActions(
        chime: () async {
          asked.chimes++;
          return null;
        },
        breathe: (body) async {
          asked.breathe.add(body);
          return (breatheError, breatheError == null ? breatheReply : <String, dynamic>{});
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
        openFolder: asked.opened.add,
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
    // The boundary holds the whole app, so dialogs over the window are in the picture too.
    await tester.pumpWidget(RepaintBoundary(
      key: boundary,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: stripTheme(),
        home: ValueListenableBuilder<bool>(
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

/// The alpha share of each second `k` of the eyes run: open .20, closed .40, and round 3's closed
/// block with only 5 seconds of reading.
double? eyesAlpha(int k) {
  final block = (k - 1) ~/ 20;
  if (block == 5 && k > 100 + 5) return null;
  return block.isEven ? .2 : .4;
}
