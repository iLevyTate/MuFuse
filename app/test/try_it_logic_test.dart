import 'package:flutter_test/flutter_test.dart';
import 'package:mufuse_strip/src/monitor_state.dart';
import 'package:mufuse_strip/src/try_it_logic.dart';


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
    Second ear(double t) => Second(t: t, shares: const {'alpha': .25}, earsNow: t <= 80 ? {'alpha': (t - 1) ~/ 20 % 2 == 0 ? .35 : .5} : null);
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

}
