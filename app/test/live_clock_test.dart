// 025: the live charts glide. Each is drawn a moment behind the newest data and moved on every
// frame, so nothing jumps when a batch arrives; when the data stops, so does the clock.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mufuse_strip/src/live_clock.dart';
import 'package:mufuse_strip/src/monitor_charts.dart';
import 'package:mufuse_strip/src/monitor_state.dart';

import 'monitor_fixture.dart';
import 'monitor_rig.dart';

void main() {
  group('Glide', () {
    test('the first data is shown at once, with nothing to catch up', () {
      final g = Glide(period: .25)..feed(100);
      expect(g.lag, 0);
      expect(g.step(.1), isFalse);
    });

    test('a new batch is glided to at the speed of time, never past it', () {
      final g = Glide(period: .25)..feed(100);
      g.feed(100.25);
      expect(g.lag, closeTo(.25, 1e-9));
      expect(g.step(.1), isTrue);
      expect(g.lag, closeTo(.15, 1e-9));
      expect(g.step(.2), isFalse); // caught up: stops there
      expect(g.lag, 0);
    });

    test('bunched batches are caught up a little faster', () {
      final g = Glide(period: .25)..feed(100);
      g.feed(100.5); // two at once
      g.step(.1);
      expect(g.lag, lessThan(.4));
    });

    test('far behind (a stall, a window opened again) it jumps to one period behind', () {
      final g = Glide(period: .25)..feed(100);
      g.feed(105);
      expect(g.lag, closeTo(.25, 1e-9));
    });

    test('data from before the newest (a new session) starts again', () {
      final g = Glide(period: 1)..feed(100);
      g.feed(50);
      expect(g.lag, 0);
    });
  });

  test('a run is cut at the shown end and grows towards its next point', () {
    final runs = [
      [(1.0, .2), (2.0, .4), (3.0, .6)],
    ];
    final cut = upTo(runs, 2.5).single;
    expect(cut.length, 3);
    expect(cut.last.$1, 2.5);
    expect(cut.last.$2, closeTo(.5, 1e-9));
    expect(upTo(runs, 3).single.length, 3);
    expect(
      upTo([
        [(5.0, .1)],
      ], 3),
      isEmpty,
    );
  });

  test('a sensor level is near 0 when flat and rises with a bigger signal', () {
    Trace of(double amp) => Trace(
      [for (var i = 0; i < 256; i++) i / 128],
      {
        'AF7': [for (var i = 0; i < 256; i++) amp * (i.isEven ? 1 : -1)],
      },
    );
    expect(liveLevel(of(0), 'AF7', 2), closeTo(0, 1e-9));
    expect(liveLevel(of(8), 'AF7', 2), greaterThan(.2));
    expect(liveLevel(of(60), 'AF7', 2), 1);
    expect(liveLevel(of(8), 'TP9', 2), isNull);
  });

  testWidgets(
    'Live keeps moving between batches, then stops when the data does',
    (tester) async {
      final rig = Rig(replayedState());
      await rig.pump(tester);
      final clock = LiveClockScope.of(
        tester.element(find.byKey(const Key('head'))),
      )!;
      expect(clock.raw.lag, 0);
      final t = rig.state.value.eeg.t.last;
      rig.state.value = reduceMonitor(rig.state.value, {
        'v': 1,
        'type': 'monitor_raw',
        't': t + .25,
        'hz': 128.0,
        'eeg': {
          for (final s in const ['TP9', 'AF7', 'AF8', 'TP10'])
            s: List<double>.filled(32, 1),
        },
        'ppg': List<double>.filled(8, 83000),
      });
      await tester.pump();
      expect(clock.raw.lag, closeTo(.25, 1e-6));
      await tester.pump(const Duration(milliseconds: 100));
      expect(clock.raw.lag, closeTo(.15, .02)); // moved on without new data
      await tester
          .pumpAndSettle(); // caught up: the clock stops, so the window settles
      expect(clock.raw.lag, 0);
    },
  );
}
