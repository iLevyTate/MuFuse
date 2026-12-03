import 'package:flutter_test/flutter_test.dart';
import 'package:mufuse_strip/src/monitor_state.dart';

import 'examples.dart';

/// `monitor_raw` with its samples ending at `t`.
Map<String, dynamic> raw(double t) => {...example('monitor_raw'), 't': t};

/// `monitor_second` at `t`, with an alpha share and contact of our choosing.
Map<String, dynamic> second(double t, {double? alpha = 0.3037, Map<String, String>? contact, List<String>? counted}) {
  final m = example('monitor_second');
  return {
    ...m,
    't': t,
    'shares': {...(m['shares'] as Map), 'alpha': alpha},
    'contact': contact ?? m['contact'],
    'counted': counted ?? m['counted'],
  };
}

void main() {
  test('every monitor example is read without error', () {
    var s = const MonitorState();
    for (final type in ['status', 'monitor_raw', 'monitor_second', 'features', 'checkin', 'observation']) {
      s = reduceMonitor(s, example(type));
    }
    expect(s.connected, isTrue);
    expect(s.eeg.t, hasLength(32));
    expect(s.seconds, hasLength(1));
    expect(s.checkins, hasLength(1));
    expect(s.observations.single.series, 'blinks_per_min');
  });

  test('messages of another version or type change nothing', () {
    const s = MonitorState();
    expect(identical(reduceMonitor(s, {...example('monitor_raw'), 'v': 2}), s), isTrue);
    expect(identical(reduceMonitor(s, {'v': 1, 'type': 'what'}), s), isTrue);
  });

  test('raw EEG keeps every sensor at 128 Hz, the last 8 s only', () {
    var s = const MonitorState();
    final start = (example('monitor_raw')['t'] as num).toDouble();
    for (var i = 0; i < 48; i++) {
      s = reduceMonitor(s, raw(start + i * 0.25)); // 12 s of 32-sample pieces
    }
    expect(s.eeg.v.keys, containsAll(['AF7', 'AF8', 'TP9', 'TP10']));
    expect(s.eeg.t.length, inInclusiveRange(8 * 128, 8 * 128 + 1));
    expect(s.eeg.v['AF7']!.length, s.eeg.t.length);
    expect(s.eeg.t.last - s.eeg.t.first, lessThanOrEqualTo(8.0));
    expect(s.eeg.t[1] - s.eeg.t[0], closeTo(1 / 128, 1e-9));
  });

  test('the pulse is kept at 32 Hz for 8 s', () {
    var s = const MonitorState();
    final start = (example('monitor_raw')['t'] as num).toDouble();
    for (var i = 0; i < 48; i++) {
      s = reduceMonitor(s, raw(start + i * 0.25));
    }
    expect(s.ppg.t.length, inInclusiveRange(8 * 32, 8 * 32 + 1));
    expect(s.ppg.t[1] - s.ppg.t[0], closeTo(1 / 32, 1e-9));
  });

  test('a clock that goes back starts the trace again', () {
    var s = reduceMonitor(const MonitorState(), raw(1000));
    s = reduceMonitor(s, raw(1000.25));
    s = reduceMonitor(s, raw(10));
    expect(s.eeg.t, hasLength(32));
    expect(s.eeg.t.last, 10);
  });

  test('seconds are kept for 2 minutes', () {
    var s = const MonitorState();
    for (var i = 0; i < 200; i++) {
      s = reduceMonitor(s, second(1000.0 + i));
    }
    expect(s.seconds.first.t, 1000.0 + 199 - 119);
    expect(s.seconds, hasLength(120));
  });

  test('a second carries shares, heart, contact, usual and progress', () {
    final s = reduceMonitor(const MonitorState(), example('monitor_second'));
    final x = s.seconds.single;
    expect(x.shares['alpha'], 0.3037);
    expect(x.shares['gamma'], 0.0337);
    expect(x.perSensor['AF8']!['alpha'], 0.3393);
    expect(x.bpm, 71.1);
    expect(x.rmssd, 43.5);
    expect(x.words['alpha_above'], 'above'); // 039: the compared alpha
    expect(s.usual!['alpha_above'], (0.12, 0.24));
    expect((s.progress.sessions, s.progress.needed), (7, 7));
    expect(s.progress.ready, isTrue);
  });

  test('an ear sensor counts in exactly the seconds the engine says so (018)', () {
    var s = reduceMonitor(const MonitorState(), second(5)); // the example counts TP9, not TP10
    final x = s.seconds.single;
    expect(x.counted, ['AF7', 'AF8', 'TP9']);
    expect(x.counts('TP9'), isTrue);
    expect(x.counts('TP10'), isFalse);
    expect(x.perSensor['TP9']!['alpha'], 0.4307);
    expect(x.ears, {'theta': 0.1712, 'alpha': 0.4221, 'beta': 0.1105});
    expect(x.earsCoverage, 0.4); // 037: from 40% of the last 30 s
    expect(x.earsNow, {'theta': 0.1688, 'alpha': 0.4307, 'beta': 0.1121});
    expect(s.earsCoverage, 0.4);
    expect(s.counts('TP9'), isTrue);
    expect(s.counts('TP10'), isFalse);
    expect(s.counts('AF7'), isTrue); // the forehead is the measure whatever its contact
    // the next second the ears are not clean: nothing of theirs is kept
    s = reduceMonitor(s, {...second(6, counted: ['AF7', 'AF8']), 'ears': null, 'sensors': {}});
    expect(s.last!.ears, isNull);
    expect(s.counts('TP9'), isFalse);
    expect(isForehead('AF7'), isTrue);
    expect(isForehead('TP9'), isFalse);
  });

  test("the ears' coverage reads as the share of the last 30 s they come from (037)", () {
    expect(earsCoverageText(.4), 'Behind the ears · from 40% of the last 30 s');
    expect(earsCoverageText(1 / 3), 'Behind the ears · from 33% of the last 30 s');
    expect(earsCoverageText(1.2), 'Behind the ears · from 100% of the last 30 s');
    expect(earsCoverageText(null), 'Behind the ears');
    final s = reduceMonitor(const MonitorState(), {...second(1), 'ears_coverage': null, 'ears_now': null});
    expect((s.earsCoverage, s.last!.earsNow), (null, null));
  });

  test("the ears' share of the last 10 s is the mean of the seconds they read clean", () {
    var s = const MonitorState();
    for (var t = 1.0; t <= 10; t++) {
      final clean = t > 6;
      s = reduceMonitor(s, {
        ...second(t, counted: clean ? ['AF7', 'AF8', 'TP9'] : ['AF7', 'AF8']),
        'ears': clean ? {'theta': .2, 'alpha': .4 + t / 100, 'beta': .1} : null,
      });
    }
    expect(s.recentEars('alpha'), closeTo(.485, 1e-9)); // .47 .. .50
    expect(s.earSeconds(), 4);
    expect(reduceMonitor(const MonitorState(), {...second(1), 'ears': null}).recentEars('alpha'), isNull);
  });

  test('hello brings the check-in answers, which tag a journal note', () {
    final s = reduceMonitor(const MonitorState(), example('hello'));
    expect(s.answers, contains('daydreaming'));
    expect(noteTags(s.answers), isNot(contains('own words')));
    expect(noteTags(s.answers).first, 'on task');
  });

  test('a counted ear never decides the forehead reading', () {
    final s = reduceMonitor(const MonitorState(), second(5, contact: {'AF7': 'good', 'AF8': 'noisy', 'TP9': 'good'}));
    expect(s.seconds.single.quality, SecondQuality.partial); // AF8, not TP9's clean second
  });

  test('an ear sensor out of contact does not spoil a forehead reading', () {
    final s = reduceMonitor(
      const MonitorState(),
      second(5, contact: {'AF7': 'good', 'AF8': 'good', 'TP9': 'none', 'TP10': 'noisy'}),
    );
    expect(s.seconds.single.quality, SecondQuality.reading);
  });

  test('a second without shares is no reading; one forehead sensor settling is partial', () {
    var s = reduceMonitor(const MonitorState(), second(5, alpha: null));
    expect(s.seconds.single.quality, SecondQuality.none);
    s = reduceMonitor(const MonitorState(), second(5, contact: {'AF7': 'good', 'AF8': 'settling'}));
    expect(s.seconds.single.quality, SecondQuality.partial);
  });

  test('status gives contact per sensor, the link and the session clock', () {
    final s = reduceMonitor(const MonitorState(), {
      ...example('status'),
      't': 1700000100.0,
      'elapsed': 100.0,
      'sensors': {'AF7': 'good', 'AF8': 'settling', 'TP9': 'good', 'TP10': 'none'},
    });
    expect(s.connected, isTrue);
    expect(s.link, 'streaming');
    expect(s.started, 1700000000.0);
    expect(s.contact('AF8'), 'settling');
    expect(s.contact('TP10'), 'none');
  });

  test('without a status, contact comes from the last second', () {
    final s = reduceMonitor(const MonitorState(), second(5, contact: {'AF7': 'noisy', 'AF8': 'good'}));
    expect(s.contact('AF7'), 'noisy');
    expect(s.contact('TP9'), isNull);
  });

  test('the share of the last 10 s is the mean of the seconds that had one', () {
    var s = const MonitorState();
    for (var i = 0; i < 20; i++) {
      s = reduceMonitor(s, second(100.0 + i, alpha: i < 10 ? 0.1 : (i == 15 ? null : 0.3)));
    }
    expect(s.recentShare('alpha'), closeTo(0.3, 1e-9));
  });

  test('the headline names the rhythm outside the usual range, and for how long', () {
    var s = const MonitorState();
    for (var i = 0; i < 10; i++) {
      s = reduceMonitor(s, second(100.0 + i)); // the example: alpha above, theta within, beta below
    }
    final h = s.headline;
    expect(h.lead, 'Alpha over the background is ');
    expect(h.emphasis, 'above your usual range');
    expect(h.tail, ', 10 of the last 10 seconds.');
    expect(h.more, contains('Heart rate above your usual.'));
  });

  test('until the usual range is known the headline says so, with no comparison', () {
    final m = {...second(5), 'usual': null, 'words': <String, String>{}, 'progress': {'sessions': 2, 'needed': 7}};
    final s = reduceMonitor(const MonitorState(), m);
    expect(s.usual, isNull);
    expect(s.progress.learning, 'Learning your usual · session 3 of 7');
    expect(s.headline.text, isNot(contains('above')));
    expect(s.headline.text, contains('Learning your usual'));
  });

  test('check-ins, observations and their ends arrive live', () {
    var s = reduceMonitor(const MonitorState(), example('checkin'));
    s = reduceMonitor(s, example('observation'));
    s = reduceMonitor(s, {...example('observation'), 'state': 'end', 't': 1700000100.0});
    expect(s.checkins.single.t, 1700000020.0);
    expect(s.observations.single.end, 1700000100.0);
  });

  test('a mark the engine took is kept', () {
    final s = const MonitorState().withMark(42, "doesn't match how I feel");
    expect(s.marks.single.label, "doesn't match how I feel");
  });

  test('look back is read from its message', () {
    final l = Lookback.of(example('lookback'));
    expect(l.id, 9);
    expect(l.minutes, hasLength(2));
    expect(l.minutes.last.nGood, 60);
    expect(l.minutes.last.values['alpha_share'], closeTo(0.2422, 1e-4));
    expect(l.leftOut, 8.0);
    expect(l.usual!['hr_bpm'], (59.0, 68.0));
    expect(l.compared['hr_bpm'], {'below': 0, 'within': 0, 'above': 2});
    expect(l.mismatches.single.t, 1700000075.0);
    expect(l.progress.ready, isTrue);
    expect(l.ended, isNull);
  });

  test('sessions are read from the reply', () {
    final rows = sessionsOf({
      'type': 'ok',
      'sessions': [
        {'id': 1, 'started': 10.0, 'ended': 20.0},
        {'id': 2, 'started': 30.0, 'ended': null},
      ],
    });
    expect([for (final r in rows) r.id], [1, 2]);
    expect(rows.last.ended, isNull);
  });

  test('hello says whether the session is being recorded', () {
    expect(reduceMonitor(const MonitorState(), example('hello')).recording, isTrue);
    expect(reduceMonitor(const MonitorState(), {...example('hello'), 'recording': null}).recording, isFalse);
  });

  test('Fit counts good seconds in a row per sensor, and is fitted after 10 on both', () {
    var s = const MonitorState();
    for (var i = 0; i < 12; i++) {
      s = reduceMonitor(s, second(100.0 + i, contact: {'AF7': 'good', 'AF8': i < 4 ? 'settling' : 'good'}));
    }
    expect(s.streak('AF7'), 12);
    expect(s.streak('AF8'), 8);
    expect(s.fitted, isFalse);
    expect(s.fitHeadline.text, 'Almost there. Hold still for a few seconds.');
    s = reduceMonitor(s, second(112, contact: {'AF7': 'good', 'AF8': 'good'}));
    s = reduceMonitor(s, second(113, contact: {'AF7': 'good', 'AF8': 'good'}));
    expect(s.fitted, isTrue);
    expect(s.fitHeadline.text, 'Ready. Both forehead sensors are reading.'); // ux pass Fi3
    expect(s.fitHeadline.emphasis, 'Ready');
  });

  test('Fit names the forehead sensor that is not reading cleanly yet', () {
    final s = reduceMonitor(const MonitorState(), second(5, contact: {'AF7': 'good', 'AF8': 'noisy', 'TP9': 'none'}));
    expect(s.fitHeadline.text, 'Almost there. AF8 is touching but not reading cleanly yet.');
    expect(s.fitHeadline.emphasis, 'AF8');
    final off = reduceMonitor(const MonitorState(), second(5, contact: {'AF7': 'none', 'AF8': 'noisy'}));
    expect(off.fitHeadline.text, 'AF7 is not touching yet.');
  });

  test('the session ending is kept', () {
    final s = reduceMonitor(const MonitorState(), example('session'));
    expect(s.ended, isTrue);
  });

  test('while the headband reconnects no sensor claims contact, not even from the last second (041)', () {
    var s = reduceMonitor(const MonitorState(), example('monitor_second'));
    s = reduceMonitor(s, {...example('status'), 'link': 'streaming'});
    expect(s.contact('AF7'), isNotNull);
    s = reduceMonitor(s, {...example('status'), 'link': 'reconnecting', 'sensors': <String, Object?>{}});
    expect(s.contact('AF7'), isNull);
    expect(s.contact('TP9'), isNull);
  });

  test("the window keeps the headband's battery from each status (042)", () {
    final s = reduceMonitor(const MonitorState(), {...example('status'), 'battery': 9});
    expect(s.battery, 9);
  });
}
