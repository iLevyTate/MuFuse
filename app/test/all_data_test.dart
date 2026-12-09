// 023 part b: every number the headband gives, there to look at. Live's third view, All data;
// the Day view's Show picker; and what Settings says the export holds.

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mufuse_strip/src/measures.dart';
import 'package:mufuse_strip/src/monitor_charts.dart';
import 'package:mufuse_strip/src/monitor_parts.dart';
import 'package:mufuse_strip/src/monitor_state.dart';
import 'package:mufuse_strip/src/monitor_view.dart';

import 'examples.dart';
import 'monitor_fixture.dart';
import 'monitor_rig.dart';

/// The engine's series, as the `features` example carries them.
final series = [for (final k in (example('features')['values'] as Map).keys) '$k'];

/// A `features` message at `t` with `values` over the example's.
Map<String, dynamic> features(double t, [Map<String, Object?> values = const {}]) {
  final m = example('features');
  return {...m, 't': t, 'values': {...(m['values'] as Map), ...values}};
}

void main() {
  group('the measures', () {
    test('every series the engine sends has a plain name, a group and a unit', () {
      expect(series, hasLength(44)); // 037: ears_coverage; 039: alpha_above
      for (final id in series) {
        final m = measureOf(id);
        expect(m, isNotNull, reason: id);
        expect(m!.name, isNot(contains('_')), reason: id);
        expect(groupOf(id), isNotNull, reason: id);
      }
      expect(allMeasures, hasLength(series.length)); // nothing the engine does not send
    });

    test('numbers read with their units', () {
      expect(measureOf('alpha_share')!.format(.2412), '24%');
      expect(measureOf('hr_bpm')!.format(71.5), '72 bpm');
      expect(measureOf('alpha_hz')!.format(10), '10.0 Hz');
      expect(measureOf('hbo_far')!.format(.0171), '+0.017 rel.');
      expect(measureOf('hbr_near')!.format(-.0067), '−0.007 rel.');
      expect(measureOf('battery_pct')!.format(80), '80%');
      expect(measureOf('gyro_dps')!.format(.016), '0.0 °/s');
      expect(measureOf('eye_mark')!.format(.25), '25%');
      expect(measureOf('exponent')!.format(null), '–');
      expect(measureOf('hr_bpm')!.rangeText((59, 68)), '59–68 bpm');
      expect(measureOf('theta_share')!.rangeText((.147, .21)), '15–21%');
      expect(measureOf('hbo_far')!.rangeText((-.04, .06)), '−0.040 to +0.060 rel.');
    });

    test('blood oxygen and the beat-to-beat swing are Experimental, nothing else is', () {
      final experimental = {for (final m in allMeasures) if (m.experimental) m.id};
      expect(experimental, {'hbo_far', 'hbo_near', 'hbr_far', 'hbr_near', 'rmssd_ms'});
    });

    test('a name says where it comes from when the name alone would not', () {
      expect(fullName('af7_alpha_share'), 'Alpha share · AF7');
      expect(fullName('ears_exponent'), '1/f slope · ears');
      expect(fullName('alpha_share'), 'Alpha share');
      expect(fullName('ears_coverage'), 'Read clean · ears');
      expect(measureOf('ears_coverage')!.format(.4), '40%');
    });
  });

  group('the features message', () {
    test('is kept second by second for 2 minutes', () {
      var s = const MonitorState();
      for (var i = 0; i < 200; i++) {
        s = reduceMonitor(s, features(1000.0 + i, {'alpha_share': .2 + i / 1000}));
      }
      expect(s.frames, hasLength(120));
      expect(s.frames.first.t, 1000.0 + 199 - 119);
      expect(s.latest('alpha_share'), closeTo(.399, 1e-9));
      expect(s.latest('battery_pct'), 80);
    });

    test("carries the half-hour words, 'usual' read as steady", () {
      final s = reduceMonitor(const MonitorState(), {
        ...features(1000),
        'words': {'alpha_share': 'a little higher', 'theta_share': 'usual', 'blinks_per_min': null},
      });
      expect(s.halfHour('alpha_share'), 'a little higher');
      expect(s.halfHour('theta_share'), 'steady');
      expect(s.halfHour('blinks_per_min'), isNull);
      expect(s.halfHour('acc_g'), isNull);
    });

    test("a mark is the share of the last minute's seconds marked", () {
      var s = const MonitorState();
      for (var i = 0; i < 90; i++) {
        s = reduceMonitor(s, features(1000.0 + i, {'eye_mark': i >= 75 ? 1.0 : 0.0, 'moving': null}));
      }
      expect(s.marked('eye_mark'), closeTo(15 / 60, 1e-9));
      expect(s.marked('moving'), isNull); // no second said
    });

    test('an ear sensor is clean in the seconds its shares come', () {
      final s = reduceMonitor(const MonitorState(), features(1000, {'tp10_alpha_share': null}));
      expect(s.sensorClean('TP9'), isTrue);
      expect(s.sensorClean('TP10'), isFalse);
    });
  });

  group('Live › All data', () {
    testWidgets('the switch has a third view', (tester) async {
      await Rig(replayedState()).pump(tester);
      await tester.tap(find.byKey(const Key('tab-All data')));
      await tester.pump();
      expect(find.byKey(const Key('all-data')), findsOneWidget);
    });

    for (final size in const [Size(1280, 830), Size(1024, 768)]) {
      testWidgets('every series shows under a plain name, never its id, at ${size.width.round()}', (tester) async {
        await Rig(replayedState()).pump(tester, live: LiveView.allData, size: size);
        expect(tester.takeException(), isNull);
        for (final id in series) {
          final row = find.byKey(Key('row-$id'));
          await tester.ensureVisible(row);
          expect(row, findsOneWidget, reason: id);
          expect(find.descendant(of: row, matching: find.text(measureOf(id)!.name)), findsOneWidget, reason: id);
        }
        for (final id in series) {
          expect(find.textContaining(id), findsNothing, reason: id);
        }
        expect(find.textContaining('_'), findsNothing);
      });
    }

    testWidgets('blood oxygen says Experimental once, on its card, and every row is relative', (tester) async {
      await Rig(replayedState()).pump(tester, live: LiveView.allData);
      final card = find.ancestor(of: find.byKey(const Key('row-hbo_far')), matching: find.byType(MCard));
      await tester.ensureVisible(card);
      expect(find.descendant(of: card, matching: find.text('Experimental')), findsOneWidget);
      for (final id in const ['hbo_far', 'hbo_near', 'hbr_far', 'hbr_near']) {
        final row = find.byKey(Key('row-$id'));
        expect(find.descendant(of: row, matching: find.text('Experimental')), findsNothing, reason: id);
        expect(find.descendant(of: row, matching: find.textContaining('rel.')), findsOneWidget, reason: id);
      }
      expect(find.textContaining('Relative: changes, not levels.'), findsOneWidget);
    });

    testWidgets('a row shows the value, your usual and the half-hour word', (tester) async {
      await Rig(replayedState()).pump(tester, live: LiveView.allData);
      final row = find.byKey(const Key('row-hr_bpm'));
      await tester.ensureVisible(row);
      final frame = replayedState().frames.last;
      expect(find.descendant(of: row, matching: find.text(measureOf('hr_bpm')!.format(frame.values['hr_bpm']))), findsOneWidget);
      expect(find.descendant(of: row, matching: find.textContaining('your usual 59–68 bpm')), findsOneWidget);
      expect(find.descendant(of: row, matching: find.text('steady')), findsOneWidget);
      expect(find.descendant(of: row, matching: find.byKey(const Key('spark-hr_bpm'))), findsOneWidget);
    });

    testWidgets("an ear sensor that is not clean says so", (tester) async {
      await Rig(replayedState()).pump(tester, live: LiveView.allData); // TP10 is settling
      await tester.ensureVisible(find.byKey(const Key('row-tp10_alpha_share')));
      expect(find.byKey(const Key('not-clean-TP10')), findsOneWidget);
      expect(find.byKey(const Key('not-clean-TP9')), findsNothing);
      expect(find.descendant(of: find.byKey(const Key('row-tp10_alpha_share')), matching: find.text('–')), findsOneWidget);
    });

    testWidgets('each sensor\'s contact is in the headband group', (tester) async {
      await Rig(replayedState()).pump(tester, live: LiveView.allData);
      for (final s in const ['AF7', 'AF8', 'TP9', 'TP10']) {
        await tester.ensureVisible(find.byKey(Key('contact-$s')));
        expect(find.byKey(Key('contact-$s')), findsOneWidget);
      }
    });

    testWidgets('without the engine it says what it needs', (tester) async {
      await Rig(const MonitorState()).pump(tester, live: LiveView.allData);
      expect(find.text(noEngineText), findsOneWidget);
    });
  });

  group('the Day view', () {
    testWidgets("the Show picker draws any measure in the rhythms lane", (tester) async {
      await Rig(replayedState().copyWith(day: () => Day.of(dayOf()))).pump(tester, tab: MonitorTab.lookBack, today: '2023-11-14');
      DayPainter painter() => tester.widget<CustomPaint>(find.byKey(const Key('day-timeline'))).painter! as DayPainter;
      expect(painter().measure, isNull); // the rhythms, as before
      expect(find.byKey(const Key('day-rhythms')), findsOneWidget);
      await tester.tap(find.byKey(const Key('day-show')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('show-group-Heart')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('show-rmssd_ms')));
      await tester.pumpAndSettle();
      expect(painter().measure?.id, 'rmssd_ms');
      expect(find.text('Show: Beat-to-beat swing'), findsOneWidget);
      expect(find.byKey(const Key('day-rhythms')), findsNothing); // forehead or ears is for the rhythms only
      await tester.tap(find.byKey(const Key('day-show')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('show-rhythms')));
      await tester.pumpAndSettle();
      expect(painter().measure, isNull);
      expect(tester.takeException(), isNull);
    });

    test('a chosen measure is drawn from the minutes, its usual shaded', () {
      final day = Day.of(dayOf());
      expect(day.minutes.first.values.keys, containsAll(['hr_bpm', 'hbo_far']));
      final lane = laneValues(day, measureOf('hr_bpm')!);
      expect(lane, isNotEmpty);
      expect(lane.length, lessThanOrEqualTo(day.minutes.length));
      // brain measures keep to minutes with 30 clean seconds, as the rhythms do
      final alpha = laneValues(day, measureOf('alpha_share')!);
      expect(alpha.length, day.minutes.where((m) => m.nGood >= 30).length);
    });
  });

  testWidgets('Settings says in one line what the export holds', (tester) async {
    await Rig(replayedState()).pump(tester);
    await tester.tap(find.byKey(const Key('settings')));
    await tester.pump();
    expect(
      find.textContaining('every measure per minute and per second, the raw samples, your notes and check-ins, and a README'),
      findsOneWidget,
    );
  });
}
