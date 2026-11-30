// Try it's timed runs (015 decision 22), worked out from the engine's `monitor_second` messages:
// blocks on the engine clock, the values of each block's seconds as they arrive, and the numbers
// each experiment shows. No points, no streaks, no scores. Pure Dart.

import 'dart:math' as math;

import 'monitor_state.dart';

/// Fewer values than this in a block and it has no reading.
const leastValues = 10;

/// One stretch of a run: what to do from `start` to `end` on the engine clock. A second (which
/// ends at its `t`) belongs to the block with start < t <= end.
class Block {
  const Block(this.kind, this.start, this.end);
  final String kind; // open, closed · blink, clench, turn · count
  final double start;
  final double end;
}

class TimedRun {
  TimedRun(this.blocks, this.value) : _values = [for (final _ in blocks) <double>[]];

  final List<Block> blocks;
  final double? Function(Second s) value;
  final List<List<double>> _values;
  double _seen = double.negativeInfinity;

  double get start => blocks.first.start;
  double get end => blocks.last.end;

  bool over(double now) => now >= end;

  /// The block running at `now`; null before the start and once it is over.
  int? at(double now) {
    for (final (i, b) in blocks.indexed) {
      if (b.start <= now && now < b.end) return i;
    }
    return null;
  }

  /// Seconds left in the block running at `now`.
  double left(double now) {
    final i = at(now);
    return i == null ? 0 : blocks[i].end - now;
  }

  /// Take the seconds not taken yet: each goes to its block, without a value it counts for nothing.
  void take(Iterable<Second> seconds) {
    for (final s in seconds) {
      if (s.t <= _seen) continue;
      _seen = s.t;
      final v = value(s);
      if (v == null || !v.isFinite) continue;
      for (final (i, b) in blocks.indexed) {
        if (b.start < s.t && s.t <= b.end) _values[i].add(v);
      }
    }
  }

  int count(int block) => _values[block].length;

  double sum(int block) => _values[block].fold(0.0, (a, b) => a + b);

  /// The block's mean, or null when it has fewer than `least` values ("no reading").
  double? mean(int block, {int least = leastValues}) {
    final n = count(block);
    return n < least || n == 0 ? null : sum(block) / n;
  }
}

/// Eyes closed vs open: `rounds` of `block` seconds with eyes open, then as long closed. The
/// forehead's alpha share, or with `ears` the ears' in the seconds they read clean (018).
TimedRun eyesRun(double start, {int rounds = 3, double block = 20, bool ears = false}) => TimedRun(
      [
        for (var i = 0; i < rounds * 2; i++) Block(i.isEven ? 'open' : 'closed', start + i * block, start + (i + 1) * block),
      ],
      ears ? (s) => (s.ears ?? const {})['alpha'] : (s) => s.shares['alpha'],
    );

class Round {
  const Round(this.open, this.closed);
  final double? open; // mean alpha share, eyes open; null: no reading
  final double? closed;

  bool get compared => open != null && closed != null;
  bool get closedHigher => compared && closed! > open!;
}

List<Round> roundsOf(TimedRun eyes) => [
      for (var i = 0; i + 1 < eyes.blocks.length; i += 2) Round(eyes.mean(i), eyes.mean(i + 1)),
    ];

/// "2 of 3 rounds", "1 of 1 round with a reading": how many compared rounds were higher closed.
String _higherOf(List<Round> rounds) {
  final compared = rounds.where((r) => r.compared).toList();
  final higher = compared.where((r) => r.closedHigher).length;
  final of = compared.length == rounds.length
      ? '${rounds.length} rounds'
      : '${compared.length} ${compared.length == 1 ? 'round' : 'rounds'} with a reading';
  return '$higher of $of';
}

/// What the rounds showed, in words about the signal; with `ears` that read clean in a round, what
/// they showed too, behind the ears, where the change is usually clearer.
String eyesSummary(List<Round> rounds, {List<Round> ears = const []}) {
  final front = rounds.any((r) => r.compared);
  if (!ears.any((r) => r.compared)) {
    return front ? 'Alpha share was higher with eyes closed in ${_higherOf(rounds)}.' : 'No round had a reading in both blocks.';
  }
  final forehead = front
      ? 'At the forehead alpha share was higher with eyes closed in ${_higherOf(rounds)}'
      : 'At the forehead no round had a reading in both blocks';
  return '$forehead; behind the ears, in ${_higherOf(ears)}.';
}

/// The line under the result when closed was not higher in most rounds: at the forehead that is
/// a common answer, not a failure. Public Muse data has alpha share rising only about 1.1 times
/// with the eyes closed at AF7/AF8, and in 18 of 63 sessions (016's rhythm check). Null otherwise.
String? eyesCommon(List<Round> rounds) {
  final compared = rounds.where((r) => r.compared).toList();
  if (compared.isEmpty) return null;
  final higher = compared.where((r) => r.closedHigher).length;
  if (higher * 2 > compared.length) return null;
  return 'At the forehead that is common: the rise is strongest at the back of the head.';
}

/// Count your heartbeat: one stretch of `span` seconds, collecting the heart rate.
TimedRun heartRun(double start, {double span = 30}) => TimedRun([Block('count', start, start + span)], (s) => s.bpm);

/// The beats the headband saw: the mean heart rate over the stretch, for its length; null with no reading.
int? beatsSeen(TimedRun heart) {
  final bpm = heart.mean(0);
  final span = heart.end - heart.start;
  return bpm == null ? null : (bpm * span / 60).round();
}

/// Eyes, jaw and movement: 10 s each of blinking, clenching the jaw and turning the head.
TimedRun tourRun(double start, {double each = 10}) => TimedRun(
      [for (final (i, kind) in const ['blink', 'clench', 'turn'].indexed) Block(kind, start + i * each, start + (i + 1) * each)],
      (s) => s.quality == SecondQuality.reading ? 0.0 : 1.0,
    );

/// Seconds of a tour block that were not a clean reading.
int leftOut(TimedRun tour, int block) => tour.sum(block).round();

/// Slow breathing (017, the 009 measure): breaths a minute while pacing, 5 s in and 5 s out.
const breathsPerMinute = 6.0;

/// Slow breathing: `usual` seconds breathing as you usually do, `pace` seconds paced, then
/// `usual` as usual again. Its seconds keep the heart rate; the swing is measured by the engine.
TimedRun breatheRun(double start, {double usual = 60, double pace = 180}) => TimedRun(
      [
        Block('before', start, start + usual),
        Block('pace', start + usual, start + usual + pace),
        Block('after', start + usual + pace, start + 2 * usual + pace),
      ],
      (s) => s.bpm,
    );

/// Where the pacing guide is at a moment: breathing in or out, its size (0 small to 1 full,
/// eased at both ends), the seconds left in this half breath and in the whole pacing block.
class Pacing {
  const Pacing({required this.inhale, required this.size, required this.left, required this.paceLeft});
  final bool inhale;
  final double size;
  final double left;
  final double paceLeft;
}

/// The guide at `now` on the engine clock; null outside the pacing block.
Pacing? pacing(TimedRun run, double now, {double rate = breathsPerMinute}) {
  final i = run.at(now);
  if (i == null || run.blocks[i].kind != 'pace') return null;
  final block = run.blocks[i];
  final half = 30 / rate;
  final into = (now - block.start) % (2 * half);
  final inhale = into < half;
  final x = inhale ? into / half : 2 - into / half; // 0 → 1 → 0 over one breath
  return Pacing(
    inhale: inhale,
    size: (.5 - .5 * math.cos(math.pi * x)).clamp(0.0, 1.0),
    left: half - into % half,
    paceLeft: block.end - now,
  );
}

/// The `breathe_measure` command for a finished run: each phase by its times on the engine clock.
Map<String, Object?> breatheCommand(TimedRun run, {double rate = breathsPerMinute}) => {
      'type': 'breathe_measure',
      'rate': rate,
      'phases': [
        for (final b in run.blocks) {'name': b.kind, 'start': b.start, 'end': b.end},
      ],
    };

/// One phase of the engine's `breathe` reply: the median swing of the beat interval within each
/// breath window, in ms (null with too little clean pulse).
class BreathePhase {
  const BreathePhase({required this.name, this.swingMs, this.hrBpm, this.windows = 0, this.movingS = 0});
  final String name;
  final double? swingMs;
  final double? hrBpm;
  final int windows;
  final double movingS;

  static BreathePhase of(Map<String, dynamic> m) => BreathePhase(
        name: '${m['name'] ?? ''}',
        swingMs: _finite(m['swing_ms']),
        hrBpm: _finite(m['hr_bpm']),
        windows: (m['windows'] as num?)?.toInt() ?? 0,
        movingS: _finite(m['moving_s']) ?? 0,
      );
}

double? _finite(Object? v) => v is num && v.isFinite ? v.toDouble() : null;

/// The engine's `breathe` reply, by phase name.
class BreatheResult {
  const BreatheResult(this.phases);
  final Map<String, BreathePhase> phases;

  double? swing(String name) => phases[name]?.swingMs;

  static BreatheResult of(Map<String, dynamic> reply) {
    final list = reply['phases'];
    return BreatheResult({
      if (list is List)
        for (final p in list)
          if (p is Map<String, dynamic>) '${p['name']}': BreathePhase.of(p),
    });
  }
}

/// Within this share of the swing before pacing, the two are "about the same".
const sameWithin = .1;

/// What the swing did, in one sentence about the pulse (never about the person).
String breatheSummary(BreatheResult r) {
  final before = r.swing('before'), pace = r.swing('pace');
  if (pace == null) return 'There was not enough clean pulse while pacing to compare.';
  final p = '${pace.round()} ms';
  if (before == null) return 'While pacing the beat-to-beat swing was $p; there was not enough clean pulse before to compare.';
  final b = '${before.round()} ms';
  if ((pace - before).abs() < sameWithin * before) return 'The beat-to-beat swing was about the same while pacing ($p) as before ($b).';
  return 'The beat-to-beat swing was ${pace > before ? 'larger' : 'smaller'} while pacing ($p) than before ($b).';
}
