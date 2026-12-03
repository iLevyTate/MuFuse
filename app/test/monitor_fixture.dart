// A session for the monitor window's tests, replayed from the stored examples
// (tests/data/serve_messages/): each message is an example with its numbers moved along in time, so
// the shapes are the engine's own. Deterministic: no randomness, no clock.

import 'dart:math' as math;

import 'package:mufuse_strip/src/monitor_state.dart';
import 'package:mufuse_strip/src/notes.dart';

import 'examples.dart';

const now = 1700000000.0; // the engine clock at the end of the replay
const sessionStart = now - 41 * 60;

double _wobble(int i, double f, [double phase = 0]) => math.sin(i * f + phase);

/// The monitor messages of the last 2 minutes and 8 s, as the engine would send them. `upTo` past
/// 120 keeps the stream going that many seconds after `now` (the demo film, 024).
List<Map<String, dynamic>> replay({
  bool usual = true,
  int sessions = 7,
  Map<String, String> contact = const {'AF7': 'good', 'AF8': 'good', 'TP9': 'good', 'TP10': 'settling'},
  bool gap = true,
  int upTo = 120,
}) {
  final second = example('monitor_second');
  final features = example('features');
  final range = <String, dynamic>{
    ...second['usual'] as Map<String, dynamic>,
    // the ears' own usual ranges (018): their alpha is much larger than the forehead's
    'ears_theta_share': [0.15, 0.19],
    'ears_alpha_share': [0.32, 0.4],
    'ears_beta_share': [0.1, 0.13],
  };
  (double, double) r(String k) => ((range[k] as List)[0] as double, (range[k] as List)[1] as double);
  String? word(String k, double? v) => usual ? usualWord(v, r(k)) : null;
  final out = <Map<String, dynamic>>[
    {...example('hello')},
  ];
  final later = upTo - 120.0; // seconds past `now`
  final blinks = [now - 2.4, now - 1.7, for (var b = now + 5.6; b < now + later + 2; b += 7.3) b];
  for (var i = 0; i < upTo; i++) {
    final t = now - 119 + i;
    final none = gap && ((i >= 62 && i < 68) || i == 115); // seconds without a reading: the person moved
    final rise = 1 / (1 + math.exp(-(i - 88) / 5)) - 1 / (1 + math.exp(-(i - 170) / 6)); // up, then back
    final alpha = .2 + .07 * rise + .006 * _wobble(i, .7);
    final above = .18 + .1 * rise + .01 * _wobble(i, .7); // 039: alpha above the slope, log10
    final theta = .18 + .008 * _wobble(i, .5, 1);
    final beta = .205 - .015 * i / 119 + .006 * _wobble(i, .9, 2);
    const delta = .31, gamma = .05;
    final bpm = 64.0 + 2 * _wobble(i, .2);
    // an ear sensor counts in the seconds it reads clean: touching well, and nobody moving (018)
    final earsCounted = [for (final e in ears) if (!none && contact[e] == 'good') e];
    final earTheta = .17 + .006 * _wobble(i, .4, 2);
    final earAlpha = .35 + .09 * rise + .008 * _wobble(i, .6, 1);
    final earBeta = .115 + .005 * _wobble(i, .8);
    out.add({
      ...second,
      't': t,
      'shares': none
          ? {for (final b in bands) b: null}
          : {'delta': delta, 'theta': theta, 'alpha': alpha, 'beta': beta, 'gamma': gamma},
      'sensors': {
        'AF7': {'theta': theta, 'alpha': alpha - .01, 'beta': beta},
        'AF8': {'theta': theta, 'alpha': alpha + .01, 'beta': beta},
        for (final e in earsCounted) e: {'theta': earTheta, 'alpha': earAlpha + (e == 'TP9' ? -.01 : .01), 'beta': earBeta},
      },
      'ears': earsCounted.isEmpty ? null : {'theta': earTheta, 'alpha': earAlpha, 'beta': earBeta},
      'ears_now': earsCounted.isEmpty ? null : {'theta': earTheta, 'alpha': earAlpha, 'beta': earBeta},
      'ears_coverage': earsCounted.isEmpty ? 0.0 : .9,
      'counted': [...forehead, ...earsCounted],
      'contact': none ? {...contact, 'AF7': 'noisy', 'AF8': 'noisy'} : contact,
      'heart': {'bpm': bpm, 'rmssd_ms': 41.0},
      'blinks_per_min': 6.0,
      'blinks': [for (final b in blinks) if (b > t - 10 && b <= t) b], // the two in the raw trace
      'oxygen': {
        'state': 'reading',
        'settle_left_s': 0.0,
        'outer': {'hbo': none ? null : .04 * _wobble(i, .15) + .05 * rise * math.exp(-(i - 88).clamp(0, 99) / 20), 'hbr': null},
        'inner': {'hbo': none ? null : .02 * _wobble(i, .15, 3), 'hbr': null},
        'unit': 'relative',
      },
      'usual': usual ? range : null,
      'words': none
          ? <String, String>{}
          : {
              for (final (k, v) in [
                ('theta_share', theta),
                ('alpha_above', above),
                ('beta_share', beta),
                ('hr_bpm', bpm),
                ('blinks_per_min', 6.0),
                if (earsCounted.isNotEmpty) ...[
                  ('ears_theta_share', earTheta),
                  ('ears_alpha_share', earAlpha),
                  ('ears_beta_share', earBeta),
                ],
              ])
                if (word(k, v) != null) k: word(k, v)!,
            },
      'progress': {'sessions': sessions, 'needed': 7},
    });
    // the same second's every measure (023), as `features` carries it
    final shown = !none;
    double? share(double v) => shown ? v : null;
    double? ear(String e, double v) => earsCounted.contains(e) ? v : null;
    final blinked = blinks.any((b) => (b - t).abs() < 1);
    out.add({
      ...features,
      't': t,
      'values': {
        ...features['values'] as Map<String, dynamic>,
        'delta_share': share(delta),
        'theta_share': share(theta),
        'alpha_share': share(alpha),
        'alpha_above': share(above),
        'beta_share': share(beta),
        'gamma_share': share(gamma),
        'exponent': share(1.49 + .02 * _wobble(i, .3)),
        'alpha_hz': share(10.0 + (i % 7 == 0 ? .25 : 0)),
        'alpha_height': share(.52 + .2 * rise + .02 * _wobble(i, .4)),
        'fit_r2': share(.993 + .004 * _wobble(i, .5)),
        for (final (s, d) in const [('af7', -.01), ('af8', .01)]) ...{
          '${s}_theta_share': share(theta),
          '${s}_alpha_share': share(alpha + d),
          '${s}_beta_share': share(beta),
          '${s}_exponent': share(1.49 + d + .02 * _wobble(i, .3)),
        },
        for (final (e, d) in const [('TP9', -.01), ('TP10', .01)]) ...{
          '${e.toLowerCase()}_theta_share': ear(e, earTheta),
          '${e.toLowerCase()}_alpha_share': ear(e, earAlpha + d),
          '${e.toLowerCase()}_beta_share': ear(e, earBeta),
          '${e.toLowerCase()}_exponent': ear(e, 1.42 + .02 * _wobble(i, .35)),
        },
        'ears_theta_share': earsCounted.isEmpty ? null : earTheta,
        'ears_alpha_share': earsCounted.isEmpty ? null : earAlpha,
        'ears_beta_share': earsCounted.isEmpty ? null : earBeta,
        'ears_exponent': earsCounted.isEmpty ? null : 1.42 + .02 * _wobble(i, .35),
        'hr_bpm': bpm,
        'rmssd_ms': 41.0 + 3 * _wobble(i, .12),
        'blinks_per_min': 6.0,
        'hbo_far': shown ? .04 * _wobble(i, .15) + .05 * rise * math.exp(-(i - 88).clamp(0, 99) / 20) : null,
        'hbo_near': shown ? .02 * _wobble(i, .15, 3) : null,
        'hbr_far': shown ? -.012 * _wobble(i, .15, .4) : null,
        'hbr_near': shown ? -.006 * _wobble(i, .15, 2) : null,
        'acc_g': none ? .09 + .03 * _wobble(i, 1.3) : .008 + .002 * _wobble(i, .9),
        'gyro_dps': none ? 14.0 + 4 * _wobble(i, 1.1) : .4 + .2 * _wobble(i, .7),
        'moving': none ? 1.0 : 0.0,
        'eye_mark': blinked ? 1.0 : 0.0,
        'tension_mark': i >= 40 && i < 43 ? 1.0 : 0.0,
        'battery_pct': i < 70 ? 81.0 : 80.0,
      },
      'words': {
        ...features['words'] as Map<String, dynamic>,
        'alpha_above': shown ? (rise > .5 ? 'a little higher' : 'usual') : null,
        'beta_share': shown ? (i > 90 ? 'a little lower' : 'usual') : null,
        if (earsCounted.isEmpty) ...{'ears_theta_share': null, 'ears_alpha_share': null, 'ears_beta_share': null},
      },
    });
  }
  // 8 s of raw signal in pieces of 32 samples (a quarter second), two blinks near the end
  final raw = example('monitor_raw');
  for (var p = 0; p < 34; p++) {
    final end = now - 8 + (p + 1) * .25 + .75 + later;
    List<double> eeg(double amp, double phase, {bool blink = false}) => [
          for (var j = 0; j < 32; j++)
            () {
              final t = end - (31 - j) / 128;
              final wax = .75 + .45 * math.sin(2 * math.pi * t / 3.7 + phase); // alpha comes and goes in bursts
              var v = amp * wax * math.sin(2 * math.pi * 10.1 * t + phase) + 2.5 * math.sin(2 * math.pi * 5.3 * t + phase);
              v += 3 * math.sin(2 * math.pi * 23 * t + 2 * phase);
              if (blink) {
                for (final b in blinks) {
                  v += (b == now - 1.7 ? 44 : 48) * math.exp(-math.pow(t - b, 2) / .008);
                }
              }
              return double.parse(v.toStringAsFixed(2));
            }(),
        ];
    out.add({
      ...raw,
      't': end,
      'eeg': {
        'TP9': eeg(6, 2.1),
        'AF7': eeg(7, 0, blink: true),
        'AF8': eeg(7, 1.3, blink: true),
        'TP10': eeg(6, 3.2),
      },
      'ppg': [
        for (var j = 0; j < 8; j++)
          () {
            final t = end - (7 - j) / 32;
            final ph = (t * 1.07) % 1;
            return 83100 - 260 * math.exp(-math.pow((ph - .18) / .06, 2)) - 90 * math.exp(-math.pow((ph - .45) / .1, 2));
          }(),
      ],
    });
  }
  out.add({
    ...example('status'),
    't': now + later,
    'elapsed': now + later - sessionStart,
    'sensors': contact,
    'line': 'alpha higher',
  });
  out.add({...example('checkin'), 't': now - 300});
  return out;
}

/// This session as the engine's `lookback` has it: 41 minutes, three check-ins, marks, a shift.
Map<String, dynamic> lookbackOf({double start = sessionStart, double? ended, bool usual = true}) {
  final example_ = example('lookback');
  final end = ended ?? now;
  final minutes = <Map<String, dynamic>>[];
  for (var t = (start / 60).floor() * 60.0; t < end; t += 60) {
    final i = (t - start) / 60;
    final moved = i >= 12 && i < 14;
    if (i >= 30 && i < 31) continue; // a minute with no reading at all
    minutes.add({
      't': t,
      'n_good': moved ? 18 : 57,
      'values': {
        'theta_share': .18 + .01 * _wobble(i.toInt(), .6),
        'alpha_share': .2 + .03 * math.exp(-math.pow((i - 33) / 3, 2)) + .01 * _wobble(i.toInt(), .9),
        'alpha_above': .18 + .12 * math.exp(-math.pow((i - 33) / 3, 2)) + .01 * _wobble(i.toInt(), .9),
        'beta_share': .2,
        'hr_bpm': 64 + (i >= 8 && i < 11 ? 9 : 0) + 1.5 * _wobble(i.toInt(), .7),
        'rmssd_ms': 40.0,
        'blinks_per_min': 12.0,
      },
    });
  }
  return {
    ...example_,
    'session': {'id': 9, 'started': start, 'ended': ended},
    'checkins': [
      {'t': start + 7 * 60, 'source': 'random', 'answer': 'a bit restless', 'text': null},
      {'t': start + 21 * 60, 'source': 'random', 'answer': 'settled', 'text': null},
      {'t': start + 33 * 60, 'source': 'self', 'answer': 'writing, absorbed', 'text': null},
    ],
    'marks': [
      {'t': start + 16 * 60, 'label': 'moment'},
      {'t': start + 33.5 * 60, 'label': "doesn't match how I feel"},
      {'t': start + 38 * 60, 'label': 'moment'},
    ],
    'observations': [
      {'series': 'hr_bpm', 'direction': 'higher', 'start': start + 8 * 60, 'end': start + 11 * 60},
      {'series': 'alpha_above', 'direction': 'higher', 'start': start + 31 * 60, 'end': start + 35 * 60},
    ],
    'minutes': minutes,
    'left_out_s': 250.0,
    'usual': usual ? example_['usual'] : null,
    'compared': usual
        ? {
            'hr_bpm': {'below': 4, 'within': 32, 'above': 4},
            'alpha_above': {'below': 5, 'within': 25, 'above': 10},
            'blinks_per_min': {'below': 14, 'within': 26, 'above': 0},
          }
        : <String, dynamic>{},
    'progress': {'sessions': usual ? 7 : 3, 'needed': 7},
  };
}

/// The fixture day's local midnight: Tuesday 14 November 2023, on this machine's clock.
final dayStart = DateTime(2023, 11, 14).millisecondsSinceEpoch / 1000;

/// A whole day as the engine's `day` has it (example in tests/data/serve_messages/day.json): three
/// sittings, 09:10–09:55, 13:30–14:20 and 16:05–16:40, with notes, check-ins, marks and shifts.
Map<String, dynamic> dayOf({bool usual = true}) {
  double at(int h, int m) => dayStart + h * 3600 + m * 60;
  final sittings = [(1, at(9, 10), at(9, 55)), (2, at(13, 30), at(14, 20)), (3, at(16, 5), at(16, 40))];
  final minutes = <Map<String, dynamic>>[];
  for (final (n, a, b) in sittings) {
    for (var t = a; t + 60 <= b; t += 60) {
      final i = ((t - dayStart) / 60).round();
      final k = (t - a) / 60;
      final afternoon = n == 2 ? 1.0 : 0.0;
      final moved = n == 1 && k >= 20 && k < 22;
      final rise = math.exp(-math.pow((k - 30) / 4, 2)) * afternoon; // alpha up mid-afternoon
      minutes.add({
        't': t,
        'n_good': moved ? 16 : 54 + i % 6,
        'values': {
          'theta_share': .19 + .012 * _wobble(i, .45),
          'alpha_share': .2 + .06 * rise + .008 * _wobble(i, .8),
          'alpha_above': .18 + .1 * rise + .01 * _wobble(i, .8),
          'beta_share': .17 - .015 * afternoon + .006 * _wobble(i, .6, 1),
          'ears_theta_share': .17 + .01 * _wobble(i, .5, 2),
          'ears_alpha_share': .36 + .08 * rise + .015 * _wobble(i, .7),
          'ears_beta_share': .12 + .006 * _wobble(i, .9),
          'exponent': 1.5,
          'hr_bpm': 66 + (n == 1 && k >= 8 && k < 12 ? 8 : 0) + 1.5 * _wobble(i, .35),
          'rmssd_ms': 42.0,
          'blinks_per_min': 12.0,
          'hbo_far': .12 * _wobble(i, .21) + .2 * rise,
          'hbo_near': .05 * _wobble(i, .21, 2),
          // the rest of every measure (023)
          'delta_share': .31 + .01 * _wobble(i, .3),
          'gamma_share': .05 + .005 * _wobble(i, .4),
          'alpha_hz': 10.1 + .2 * _wobble(i, .25),
          'alpha_height': .5 + .25 * rise + .03 * _wobble(i, .5),
          'fit_r2': .99,
          for (final s in const ['af7', 'af8', 'tp9', 'tp10']) ...{
            '${s}_theta_share': .19 + .01 * _wobble(i, .45, s.length * 1.0),
            '${s}_alpha_share': (s.startsWith('tp') ? .36 : .2) + .06 * rise + .01 * _wobble(i, .8, s.length * 1.0),
            '${s}_beta_share': .16 + .006 * _wobble(i, .6, 1),
            '${s}_exponent': 1.48 + .03 * _wobble(i, .3),
          },
          'ears_exponent': 1.42,
          'hbr_far': -.05 * _wobble(i, .21) - .06 * rise,
          'hbr_near': .02 * _wobble(i, .21, 1),
          'acc_g': moved ? .07 : .009 + .002 * _wobble(i, .9),
          'gyro_dps': moved ? 11.0 : .5 + .2 * _wobble(i, .7),
          'moving': moved ? 1.0 : 0.0,
          'eye_mark': 0.0,
          'tension_mark': 0.0,
          'battery_pct': 95 - (t - at(9, 10)) / 600,
        },
      });
    }
  }
  return {
    ...example('day'),
    'date': '2023-11-14',
    'start': dayStart,
    'end': dayStart + 86400,
    'sessions': [for (final (n, a, b) in sittings) {'id': n, 'started': a, 'ended': b}],
    'minutes': minutes,
    'notes': [
      {'t': at(9, 14), 'text': 'Coffee, then straight into the planning call.', 'tags': ['planning']},
      {'t': at(14, 0), 'text': 'Stuck on the same paragraph for twenty minutes, then it came.', 'tags': <String>[]},
      {'t': at(16, 20), 'text': 'Walked round the block first.', 'tags': ['on task']},
    ],
    'checkins': [
      {'t': at(9, 30), 'source': 'random', 'answer': 'on task', 'text': null},
      {'t': at(13, 45), 'source': 'random', 'answer': 'daydreaming', 'text': null},
      {'t': at(14, 12), 'source': 'shift', 'answer': 'planning', 'text': null},
      {'t': at(16, 30), 'source': 'self', 'answer': 'nothing much', 'text': null},
    ],
    'marks': [
      {'t': at(9, 40), 'label': 'moment'},
      {'t': at(14, 3), 'label': "doesn't match how I feel"},
    ],
    'observations': [
      {'series': 'hr_bpm', 'direction': 'higher', 'start': at(9, 18), 'end': at(9, 22)},
      {'series': 'alpha_above', 'direction': 'higher', 'start': at(13, 57), 'end': at(14, 4)},
    ],
    'usual': usual
        ? {
            'theta_share': [0.17, 0.21],
            'alpha_above': [0.12, 0.24],
            'beta_share': [0.15, 0.19],
            'ears_theta_share': [0.15, 0.19],
            'ears_alpha_share': [0.32, 0.4],
            'ears_beta_share': [0.11, 0.13],
            'hr_bpm': [62.0, 70.0],
          }
        : null,
    'previous': '2023-11-13',
    'next': '2023-11-16',
  };
}

/// One more second of a sitting at engine time `t`: the status, then the `monitor_second`, with
/// the alpha share and heart rate of our choosing (null: none that second).
/// The ears count only when `earsAlpha` is given: TP9 then reads clean with that alpha share.
MonitorState tick(MonitorState s, double t, {double? alpha = .3, double? bpm = 64, Map<String, String>? contact, double? earsAlpha}) {
  final sensors = contact ?? const {'AF7': 'good', 'AF8': 'good', 'TP9': 'good', 'TP10': 'settling'};
  s = reduceMonitor(s, {...example('status'), 't': t, 'elapsed': t - sessionStart, 'sensors': sensors});
  final m = example('monitor_second');
  final perSensor = {...(m['sensors'] as Map)}..remove('TP9');
  return reduceMonitor(s, {
    ...m,
    't': t,
    'shares': {...(m['shares'] as Map), 'alpha': alpha},
    'sensors': {...perSensor, if (earsAlpha != null) 'TP9': {'theta': .17, 'alpha': earsAlpha, 'beta': .11}},
    'ears': earsAlpha == null ? null : {'theta': .17, 'alpha': earsAlpha, 'beta': .11},
    'ears_now': earsAlpha == null ? null : {'theta': .17, 'alpha': earsAlpha, 'beta': .11},
    'counted': [...forehead, if (earsAlpha != null) 'TP9'],
    'heart': {...(m['heart'] as Map), 'bpm': bpm},
    'contact': sensors,
  });
}

/// The window's state after the replay, with this session's look back for the timeline.
MonitorState replayedState({bool usual = true, int sessions = 7, Map<String, String>? contact, bool gap = true}) {
  var s = const MonitorState();
  for (final m in replay(usual: usual, sessions: sessions, gap: gap, contact: contact ?? const {'AF7': 'good', 'AF8': 'good', 'TP9': 'good', 'TP10': 'settling'})) {
    s = reduceMonitor(s, m);
  }
  return s.copyWith(current: () => Lookback.of(lookbackOf(usual: usual)), notes: notesOf(example('notes')));
}
