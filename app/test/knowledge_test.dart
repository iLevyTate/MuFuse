// The window's reading of the engine's command replies (015 stages 3b, 5, 6): the knowledge base,
// the weeks-long patterns and the chat model's status, from the stored examples.

import 'package:flutter_test/flutter_test.dart';
import 'package:mufuse_strip/src/monitor_state.dart';
import 'package:mufuse_strip/src/notes.dart';

import 'examples.dart';

void main() {
  final notes = notesOf(example('notes'));

  test('the notes are read with their tier, series, what moves them and sources', () {
    final alpha = noteById(notes, 'alpha')!;
    expect(alpha.title, 'Alpha');
    expect(alpha.tier, 'Personal pattern'); // 039: well established at the back of the head only
    expect(alpha.series, containsAll(['alpha_above', 'alpha_share'])); // 039
    expect(alpha.movesIt, startsWith('closing the eyes raises it'));
    expect(alpha.sources, isNotEmpty);
    expect(notes.map((n) => n.tier).toSet(), {'Well established', 'Personal pattern', 'Experimental', 'Mostly not brain'});
  });

  test("a note's body is paragraphs, each line joined", () {
    final alpha = noteById(notes, 'alpha')!;
    expect(alpha.paragraphs.first, startsWith('Alpha is the part of the forehead signal that rises and falls 8 to 13 times a second. Under the'));
    const wrapped = Note(id: 'x', title: 'X', tier: 'Experimental', body: 'One line\nwrapped.\n\nTwo.\n');
    expect(wrapped.paragraphs, ['One line wrapped.', 'Two.']);
  });

  test('a reply without notes gives none', () {
    expect(notesOf({'v': 1, 'type': 'ok'}), isEmpty);
    expect(notesOf({'notes': 'nope'}), isEmpty);
  });

  test("'What you're seeing' follows the measure that moved most recently, else alpha", () {
    expect(seeingNote(notes, const [])!.id, 'alpha');
    expect(
      seeingNote(notes, const [
        ObservationSeen('hr_bpm', 100, end: 160),
        ObservationSeen('blinks_per_min', 200),
        ObservationSeen('beta_share', 150),
      ])!.id,
      'blinks',
    );
    expect(seeingNote(notes, const [ObservationSeen('not_a_series', 10)])!.id, 'alpha');
    expect(seeingNote(const [], const []), isNull);
  });

  test('patterns are read, with how many random check-ins were answered', () {
    final p = Patterns.of(example('patterns'));
    expect(p.answered, 23);
    final row = p.rows.single;
    expect((row.answer, row.when, row.hits, row.n), ('worry', 'after blink rate higher', 3, 5));
    expect(row.effectPts, 40.0);
    expect(row.sentence, 'When you answered “worry” after blink rate higher (n = 5): 3 of 5 times, +40 points against all your random check-ins.');
    final none = Patterns.of({'patterns': [], 'random_answered': 4});
    expect(none.rows, isEmpty);
    expect(none.empty, 'Patterns appear after a few weeks of random check-ins (4 answered so far).');
  });

  test('the model status gives the offer in GB and the download progress', () {
    final m = ModelStatus.of(example('model'));
    expect(m.installed, isNull);
    expect(m.offerName, 'Qwen3.5-4B-Q4_K_M.gguf');
    expect(m.offerGb, '2.7');
    expect(m.fetching, isTrue);
    expect(m.progress, closeTo(1043 / 2741, 1e-9));
    expect(m.progressText, '1.0 of 2.7 GB');
    expect(m.offerTitle, 'Qwen3.5 4B'); // ux pass G4: the friendly name
    expect(m.folder, isNotNull);
    expect(m.error, isNull);
    final done = ModelStatus.of({...example('model'), 'installed': 'a.gguf', 'fetching': false, 'progress': null, 'own': ['a.gguf', 'mine.gguf']});
    expect(done.installed, 'a.gguf');
    expect(done.progress, isNull);
    expect(done.own, ['a.gguf', 'mine.gguf']);
  });

  test('hello carries the tone switch, and forgetting is remembered', () {
    var s = reduceMonitor(const MonitorState(), {...example('hello'), 'tone': false});
    expect(s.tone, isFalse);
    s = reduceMonitor(s, example('hello'));
    expect(s.tone, isTrue);
    expect(s.forgetting, isFalse);
    s = reduceMonitor(s, {'v': 1, 'type': 'forgetting', 't': 1.0});
    expect(s.forgetting, isTrue);
  });
}
