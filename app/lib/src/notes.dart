// The knowledge base as the window reads it (015 decisions 20-21): one note per measure, from the
// engine's `notes` command (src/mufuse/learn/notes/*.md). One source for Learn and for "What
// you're seeing" on Live; the text is shown as written, never re-worded here. Pure Dart.

import 'monitor_state.dart';

class Note {
  const Note({
    required this.id,
    required this.title,
    required this.tier,
    this.series = const [],
    this.movesIt = '',
    this.sources = const [],
    this.body = '',
  });

  factory Note.of(Map<String, dynamic> m) => Note(
        id: '${m['id'] ?? ''}',
        title: '${m['title'] ?? ''}',
        tier: '${m['tier'] ?? ''}',
        series: [for (final s in (m['series'] as List? ?? const [])) '$s'],
        movesIt: '${m['moves_it'] ?? ''}',
        sources: [for (final s in (m['sources'] as List? ?? const [])) '$s'],
        body: '${m['body'] ?? ''}',
      );

  final String id;
  final String title;
  final String tier; // Well established / Personal pattern / Experimental / Mostly not brain
  final List<String> series; // the measures it explains
  final String movesIt; // what else changes it
  final List<String> sources;
  final String body;

  /// The body's paragraphs, the lines of each joined: the files wrap at 100 columns.
  List<String> get paragraphs => [
        for (final p in body.split(RegExp(r'\n\s*\n')))
          if (p.trim().isNotEmpty) p.trim().split(RegExp(r'\s*\n\s*')).join(' '),
      ];

  bool explains(String s) => series.contains(s);
}

/// The notes of a `notes` reply; none when it has none.
List<Note> notesOf(Map<String, dynamic> reply) => [
      for (final n in (reply['notes'] is List ? reply['notes'] as List : const []))
        if (n is Map<String, dynamic>) Note.of(n),
    ];

Note? noteById(List<Note> notes, String id) {
  for (final n in notes) {
    if (n.id == id) return n;
  }
  return null;
}

/// The note that explains `series`, if any does.
Note? noteFor(List<Note> notes, String series) {
  for (final n in notes) {
    if (n.explains(series)) return n;
  }
  return null;
}

/// Where a measure comes from, in words (ux pass G4, Le1): never the engine's series ids.
String seriesName(String id) {
  if (id.startsWith('af7_')) return 'left forehead';
  if (id.startsWith('af8_')) return 'right forehead';
  if (id.startsWith('ears_')) return 'behind the ears';
  if (id.startsWith('tp9')) return 'behind the left ear';
  if (id.startsWith('tp10')) return 'behind the right ear';
  if (id.startsWith('hbo') || id.startsWith('hbr')) return 'the light on the forehead';
  if (id.endsWith('_share') || id == 'exponent') return 'both forehead sensors';
  return switch (id) {
    'hr_bpm' || 'rmssd_ms' => 'heart (from the light)',
    'blinks_per_min' => 'blinks (both forehead sensors)',
    'interoception' => 'your own count against the heart',
    'limits' => 'every reading',
    'quality' => 'signal quality',
    'usual' => 'every comparison',
    _ => id.replaceAll('_', ' '),
  };
}

/// The places a note's measures come from, each once: "Both forehead sensors · left forehead ·
/// right forehead".
String seriesLine(Note n) {
  final names = <String>[];
  for (final s in n.series) {
    final name = seriesName(s);
    if (!names.contains(name)) names.add(name);
  }
  final line = names.join(' · ');
  return line.isEmpty ? line : line[0].toUpperCase() + line.substring(1);
}

/// The sentences of `text`, in order: a stop, a question or an exclamation mark, then a space and
/// a capital or a digit.
List<String> sentences(String text) =>
    [for (final s in text.trim().split(RegExp(r'(?<=[.!?])\s+(?=[A-Z0-9“"])'))) if (s.isNotEmpty) s];

/// The note for "What you're seeing": the measure that moved most recently, else alpha share.
Note? seeingNote(List<Note> notes, List<ObservationSeen> observations) {
  final latest = [...observations]..sort((a, b) => b.start.compareTo(a.start));
  for (final o in latest) {
    final n = noteFor(notes, o.series);
    if (n != null) return n;
  }
  return noteById(notes, 'alpha');
}
