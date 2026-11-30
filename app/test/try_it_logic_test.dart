import 'package:flutter_test/flutter_test.dart';
import 'package:mufuse_strip/src/monitor_state.dart';
import 'package:mufuse_strip/src/try_it_logic.dart';

import 'examples.dart';

Second sec(double t, {double? alpha, double? bpm, bool good = true}) => Second(
      t: t,
      shares: {'alpha': alpha},
      contact: good ? const {'AF7': 'good', 'AF8': 'good'} : const {'AF7': 'noisy', 'AF8': 'good'},
      bpm: bpm,
    );

void main() {
  test('eyes closed vs open is three rounds of 20 s open, then 20 s closed', () {
    final run = eyesRun(100);
    expect([for (final b in run.blocks) b.kind], ['open', 'closed', 'open', 'closed', 'open', 'closed']);
    expect((run.blocks.first.start, run.blocks.first.end), (100.0, 120.0));
    expect(run.end, 220.0);
    expect(run.at(99.9), isNull);
    expect(run.at(100), 0);
    expect(run.at(139.5), 1);
    expect(run.at(220), isNull);
    expect(run.left(125.2), closeTo(14.8, 1e-9));
    expect(run.over(219.9), isFalse);
    expect(run.over(220), isTrue);
  });

  test('each block takes the alpha share of its seconds, once each, skipping seconds without one', () {
    final run = eyesRun(100);
    final seconds = [
      for (var t = 95.0; t <= 140; t++) sec(t, alpha: t == 110 ? null : (t <= 120 ? .2 : .4)),
    ];
    run.take(seconds.sublist(0, 20));
    run.take(seconds); // again, overlapping: nothing counted twice
    expect(run.count(0), 19); // 101..120, less the second without a share
    expect(run.mean(0), closeTo(.2, 1e-12));
    expect(run.count(1), 20); // 121..140
    expect(run.mean(1), closeTo(.4, 1e-12));
    expect(run.mean(2), isNull); // nothing yet: "no reading"
  });

  test('a block with fewer than 10 values has no reading', () {
    final run = eyesRun(0);
    run.take([for (var t = 1.0; t <= 9; t++) sec(t, alpha: .3)]);
    expect(run.count(0), 9);
    expect(run.mean(0), isNull);
    run.take([sec(10, alpha: .3)]);
    expect(run.mean(0), closeTo(.3, 1e-12));
  });

  test('rounds compare open with closed, and say how many rounds had a reading for both', () {
    final run = eyesRun(0);
    double alpha(double t) {
      final block = ((t - 1) / 20).floor();
      return const [.22, .41, .24, .30, .25, .20][block];
    }

    run.take([for (var t = 1.0; t <= 120; t++) sec(t, alpha: alpha(t))]);
    final rounds = roundsOf(run);
    expect(rounds, hasLength(3));
    for (final (i, (open, closed)) in const [(.22, .41), (.24, .30), (.25, .20)].indexed) {
      expect(rounds[i].open, closeTo(open, 1e-9));
      expect(rounds[i].closed, closeTo(closed, 1e-9));
    }
    expect(rounds.map((r) => r.closedHigher), [true, true, false]);
    expect(eyesSummary(rounds), 'Alpha share was higher with eyes closed in 2 of 3 rounds.');
    final partial = eyesRun(0)..take([for (var t = 1.0; t <= 40; t++) sec(t, alpha: t <= 20 ? .2 : .3)]);
    expect(eyesSummary(roundsOf(partial)), 'Alpha share was higher with eyes closed in 1 of 1 round with a reading.');
    expect(eyesSummary(roundsOf(eyesRun(0))), 'No round had a reading in both blocks.');
    // closed higher in most rounds: nothing more to say
    expect(eyesCommon(rounds), isNull);
    expect(eyesCommon(roundsOf(partial)), isNull);
    expect(eyesCommon(roundsOf(eyesRun(0))), isNull);
  });

  test('a small or no rise at the forehead is called a common answer, not a failure', () {
    // public Muse data: at AF7/AF8 closing the eyes rose alpha share in 18 of 63 sessions (016)
    final run = eyesRun(0)
      ..take([for (var t = 1.0; t <= 120; t++) sec(t, alpha: (t > 20 && t <= 40) ? .3 : .25)]); // round 1 only
    final rounds = roundsOf(run);
    expect(eyesSummary(rounds), 'Alpha share was higher with eyes closed in 1 of 3 rounds.');
    expect(eyesCommon(rounds), 'At the forehead that is common: the rise is strongest at the back of the head.');
    final none = eyesRun(0)..take([for (var t = 1.0; t <= 120; t++) sec(t, alpha: .25)]);
    expect(eyesSummary(roundsOf(none)), 'Alpha share was higher with eyes closed in 0 of 3 rounds.');
    expect(eyesCommon(roundsOf(none)), isNotNull);
  });

  test("the ears' run takes the ears' alpha, only in the seconds they read clean (018)", () {
    // the ears read clean in rounds 1 and 2; round 3 they were not counted
    Second ear(double t) => Second(t: t, shares: const {'alpha': .25}, ears: t <= 80 ? {'alpha': (t - 1) ~/ 20 % 2 == 0 ? .35 : .5} : null);
    final seconds = [for (var t = 1.0; t <= 120; t++) ear(t)];
    final ears = eyesRun(0, ears: true)..take(seconds);
    final forehead = eyesRun(0)..take(seconds);
    final rounds = roundsOf(ears);
    expect(rounds.map((r) => r.compared), [true, true, false]);
    expect(rounds.first.closed, closeTo(.5, 1e-9));
    expect(
      eyesSummary(roundsOf(forehead), ears: rounds),
      'At the forehead alpha share was higher with eyes closed in 0 of 3 rounds; behind the ears, '
      'in 2 of 2 rounds with a reading.',
    );
    // without a clean ear round the sentence is the forehead's alone, as before
    expect(eyesSummary(roundsOf(forehead), ears: roundsOf(eyesRun(0, ears: true))), eyesSummary(roundsOf(forehead)));
  });

  test('the beats the headband saw are the mean heart rate over the 30 s, times a half', () {
    final run = heartRun(0);
    expect(run.end, 30.0);
    run.take([for (var t = 1.0; t <= 30; t++) sec(t, bpm: t.toInt().isEven ? 66 : 70)]);
    expect(beatsSeen(run), 34); // 68 bpm for half a minute
    expect(beatsSeen(heartRun(0)), isNull);
  });

  test('the tour counts the seconds of each prompt that were left out of the readings', () {
    final run = tourRun(0);
    expect([for (final b in run.blocks) b.kind], ['blink', 'clench', 'turn']);
    expect(run.end, 30.0);
    run.take([
      for (var t = 1.0; t <= 30; t++)
        sec(t, alpha: t > 20 ? null : .2, good: !(t > 10 && t <= 14)),
    ]);
    expect([for (var i = 0; i < 3; i++) leftOut(run, i)], [0, 4, 10]);
    expect([for (var i = 0; i < 3; i++) run.count(i)], [10, 10, 10]);
  });

  group('slow breathing', () {
    test('a minute as usual, three minutes paced, a minute as usual again: five minutes', () {
      final run = breatheRun(100);
      expect([for (final b in run.blocks) b.kind], ['before', 'pace', 'after']);
      expect([for (final b in run.blocks) (b.start, b.end)], [(100.0, 160.0), (160.0, 340.0), (340.0, 400.0)]);
      expect(run.end - run.start, 300.0);
    });

    test('the guide grows over 5 s breathing in and shrinks over 5 s breathing out, on the engine clock', () {
      final run = breatheRun(100);
      expect(pacing(run, 159.9), isNull); // before pacing
      expect(pacing(run, 340), isNull); // after it
      final p0 = pacing(run, 160)!;
      expect((p0.inhale, p0.size, p0.left), (true, 0.0, 5.0));
      expect(p0.paceLeft, 180.0);
      final p1 = pacing(run, 162.5)!;
      expect(p1.inhale, isTrue);
      expect(p1.size, closeTo(.5, 1e-9));
      expect(p1.left, closeTo(2.5, 1e-9));
      final p2 = pacing(run, 165)!;
      expect((p2.inhale, p2.size), (false, 1.0));
      expect(p2.left, closeTo(5, 1e-9));
      final p3 = pacing(run, 168)!;
      expect(p3.inhale, isFalse);
      expect(p3.size, lessThan(.5));
      expect(p3.left, closeTo(2, 1e-9));
      expect(pacing(run, 170)!.inhale, isTrue); // the next breath
      expect(pacing(run, 170)!.size, closeTo(0, 1e-9));
      expect(pacing(run, 339)!.paceLeft, closeTo(1, 1e-9));
      // the size eases at both ends and never leaves 0 to 1
      for (var t = 160.0; t < 340; t += .25) {
        expect(pacing(run, t)!.size, inInclusiveRange(0, 1));
      }
    });

    test('the engine is asked for the three phases by their times on its clock', () {
      expect(breatheCommand(breatheRun(100)), {
        'type': 'breathe_measure',
        'rate': 6.0,
        'phases': [
          {'name': 'before', 'start': 100.0, 'end': 160.0},
          {'name': 'pace', 'start': 160.0, 'end': 340.0},
          {'name': 'after', 'start': 340.0, 'end': 400.0},
        ],
      });
    });

    test("the engine's reply: the swing of each phase, a missing phase has none", () {
      final r = BreatheResult.of(example('breathe'));
      expect(r.swing('before'), 109.1);
      expect(r.swing('pace'), 178.7);
      expect(r.swing('after'), isNull);
      expect(r.phases['pace']!.windows, 6);
      expect(BreatheResult.of({'type': 'breathe', 'phases': 'nonsense'}).phases, isEmpty);
    });

    BreatheResult result(double? before, double? pace, [double? after]) => BreatheResult.of({
          'type': 'breathe',
          'phases': [
            {'name': 'before', 'swing_ms': before},
            {'name': 'pace', 'swing_ms': pace},
            {'name': 'after', 'swing_ms': after},
          ],
        });

    test('one plain sentence about the swing, larger, smaller or about the same', () {
      expect(breatheSummary(BreatheResult.of(example('breathe'))), 'The beat-to-beat swing was larger while pacing (179 ms) than before (109 ms).');
      expect(breatheSummary(result(150, 90)), 'The beat-to-beat swing was smaller while pacing (90 ms) than before (150 ms).');
      expect(breatheSummary(result(100, 108)), 'The beat-to-beat swing was about the same while pacing (108 ms) as before (100 ms).');
      expect(breatheSummary(result(null, 120)), 'While pacing the beat-to-beat swing was 120 ms; there was not enough clean pulse before to compare.');
      expect(breatheSummary(result(100, null)), 'There was not enough clean pulse while pacing to compare.');
      expect(breatheSummary(result(null, null)), 'There was not enough clean pulse while pacing to compare.');
      // the pulse only: no words about the person
      for (final s in [breatheSummary(result(100, 200)), breatheSummary(result(200, 100))]) {
        for (final word in ['relax', 'calm', 'stress', 'health', 'better', 'worse', 'you are']) {
          expect(s.toLowerCase(), isNot(contains(word)), reason: word);
        }
      }
    });
  });
}
