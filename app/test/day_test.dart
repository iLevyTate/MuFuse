// The Day view's data (019): the engine's `day` reply read, the day's stretches of recording on
// one line with the gaps between them left empty, and the signal around a note in words.

import 'package:flutter_test/flutter_test.dart';
import 'package:mufuse_strip/src/monitor_charts.dart';
import 'package:mufuse_strip/src/monitor_day.dart';
import 'package:mufuse_strip/src/monitor_state.dart';

import 'examples.dart';
import 'monitor_fixture.dart';

void main() {
  final day = Day.of(example('day'));

  test("the example day is read: sessions, minutes, the person's notes, check-ins and marks", () {
    expect(day.date, '2023-11-14');
    expect(day.sessions.single.id, 1);
    expect(day.sessions.single.ended, isNull);
    expect(day.minutes, hasLength(2));
    expect(day.minutes.first.values['ears_alpha_share'], 0.2486);
    expect(day.minutes.last.values['hbo_near'], 0.0135);
    expect(day.notes.single.text, 'Coffee, then the planning call.');
    expect(day.notes.single.tags, ['work']);
    expect(day.checkins.single.answer, 'daydreaming');
    expect(day.marks.single.label, 'moment');
    expect(day.observations, isEmpty);
    expect(day.usual, isNull);
    expect((day.previous, day.next), (null, null));
    expect(day.isEmpty, isFalse);
  });

  test('the date reads as a person would say it', () {
    expect(dayTitle('2023-11-14'), 'Tuesday 14 November');
    expect(dayTitle('2026-11-30'), 'Monday 30 November');
    expect(shortDay('2026-11-29'), 'Sun 29 Nov');
    expect(dateOf(DateTime(2026, 3, 7)), '2026-03-07');
  });

  test('the day is the stretches that hold something, one per sitting, the gaps left out', () {
    expect(day.segments, [(1699999980.0, 1700000100.0)]); // a minute began before the session did
    final three = Day.of(dayOf());
    expect(three.segments, hasLength(3));
    for (final (a, b) in three.segments) {
      expect(b, greaterThan(a));
    }
    // a note written between sittings gets a stretch of its own
    final between = Day.of({...dayOf(), 'notes': [{'t': dayStart + 12 * 3600, 'text': 'lunch', 'tags': <String>[]}]});
    expect(between.segments, hasLength(4));
  });

  test('a day with nothing in it says so and names the nearest days', () {
    final empty = Day.of({'date': '2023-11-15', 'start': 0.0, 'end': 86400.0, 'previous': '2023-11-14', 'next': null});
    expect(empty.isEmpty, isTrue);
    expect(empty.segments, isEmpty);
    expect(empty.previous, '2023-11-14');
  });

  test('the axis gives each stretch its share of the width and the gaps a fixed room', () {
    final axis = DayAxis(const [(0.0, 100.0), (200.0, 300.0)], 0, 228, gap: 28);
    expect(axis.x(0), 0);
    expect(axis.x(100), 100);
    expect(axis.x(200), 128);
    expect(axis.x(300), 228);
    expect(axis.x(150), 100); // inside a gap: held at the stretch before it, never stretched
    expect(axis.x(-50), 0);
    // a short stretch still gets room to be seen
    final short = DayAxis(const [(0.0, 1000.0), (2000.0, 2010.0)], 0, 528, gap: 28, least: 24);
    expect(short.parts.last.$4 - short.parts.last.$3, 24);
    expect(short.parts.first.$4 - short.parts.first.$3, 476);
  });

  test("around a note: the signal in the 5 minutes around it, in values before a usual exists", () {
    expect(noteLines(day, 1700000020), [
      ('Forehead', 'alpha 25% · theta 22% · beta 14%'),
      ('Behind the ears', 'alpha 25% · theta 22% · beta 14%'),
      ('Heart', '72 bpm'),
      ('Blood oxygen', 'deeper +0.14 · scalp −0.02, relative'),
    ]);
    expect(noteLines(day, 1700000020 + 3600), isEmpty); // nothing recorded then
  });

  test('around a note, against the usual: words about the signal, never the person', () {
    final usual = {
      'alpha_share': [0.16, 0.22],
      'theta_share': [0.2, 0.25],
      'beta_share': [0.12, 0.18],
      'ears_alpha_share': [0.3, 0.4],
      'hr_bpm': [60.0, 75.0],
    };
    final lines = noteLines(Day.of({...example('day'), 'usual': usual}), 1700000020);
    expect(lines[0], ('Forehead', 'alpha above your usual · theta within · beta within'));
    expect(lines[1], ('Behind the ears', 'alpha below your usual · theta 22% · beta 14%'));
    expect(lines[2], ('Heart', '72 bpm, within your usual'));
    for (final (_, text) in lines) {
      expect(text, isNot(matches(RegExp(r'\byou are\b|calm|stress|anxious|focus', caseSensitive: false))));
    }
  });

  test('the line under the date sums the day up', () {
    expect(daySummary(day), '2 minutes recorded · 1 session · 1 note · 1 check-in · 1 mark');
    expect(daySummary(Day.of(dayOf())), startsWith('2 h 10 min recorded · 3 sessions · 3 notes'));
  });
}
