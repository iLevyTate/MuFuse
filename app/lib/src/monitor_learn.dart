// Learn (015 decisions 20-21): the knowledge base, one note per measure, from the engine's `notes`
// command. The list gives each note's title, its tier and the measures it explains; the note shows
// its text as written, what else moves the measure, and its sources. Every note carries its tier.

import 'package:flutter/material.dart';

import 'monitor_paint.dart';
import 'monitor_parts.dart';
import 'notes.dart';
import 'theme.dart';

class LearnPage extends StatefulWidget {
  const LearnPage({super.key, required this.notes, this.connected = true, this.initial = 'alpha'});
  final List<Note> notes;
  final bool connected;
  final String initial; // the note shown first

  @override
  State<LearnPage> createState() => _LearnPageState();
}

class _LearnPageState extends State<LearnPage> {
  late String _shown = widget.initial;

  @override
  Widget build(BuildContext context) {
    final notes = widget.notes;
    if (notes.isEmpty) {
      return Center(
        child: Text(
          widget.connected ? 'Reading the notes…' : 'The notes come from the engine. Start it to read them.',
          style: const TextStyle(fontSize: 15, color: inkSoft),
        ),
      );
    }
    final note = noteById(notes, _shown) ?? notes.first;
    return Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SizedBox(
        width: (MediaQuery.sizeOf(context).width * .27).clamp(280.0, 360.0),
        child: MCard(
          padding: const EdgeInsets.fromLTRB(12, 16, 12, 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const Padding(padding: EdgeInsets.only(left: 6), child: Cap('What each measure is')),
            const SizedBox(height: 10),
            Expanded(
              child: ListView(children: [
                for (final n in notes)
                  _NoteTile(note: n, selected: n.id == note.id, onTap: () => setState(() => _shown = n.id)),
              ]),
            ),
          ]),
        ),
      ),
      const SizedBox(width: 24),
      Expanded(child: NoteView(note: note)),
    ]);
  }
}

/// The measures a note explains, as the engine names them.
String seriesLine(Note n) => n.series.join(' · ');

class _NoteTile extends StatelessWidget {
  const _NoteTile({required this.note, required this.selected, required this.onTap});
  final Note note;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          onTap: onTap,
          behavior: HitTestBehavior.opaque,
          child: Container(
            key: Key('note-${note.id}'),
            margin: const EdgeInsets.only(bottom: 4),
            padding: const EdgeInsets.fromLTRB(10, 9, 10, 9),
            decoration: BoxDecoration(
              color: selected ? paper(.07) : null,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: selected ? paper(.12) : Colors.transparent),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(
                  child: Text(note.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w500)),
                ),
                const SizedBox(width: 8),
                Tier(note.tier, kind: tierKind(note.tier)),
              ]),
              const SizedBox(height: 3),
              Text(seriesLine(note), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontFamily: mono, fontSize: 10.5, color: caption)),
            ]),
          ),
        ),
      );
}

/// One note: its tier, title, text, what else moves the measure, and where it comes from.
class NoteView extends StatelessWidget {
  const NoteView({super.key, required this.note});
  final Note note;

  @override
  Widget build(BuildContext context) => MCard(
        padding: const EdgeInsets.fromLTRB(28, 22, 28, 22),
        child: SingleChildScrollView(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              const Cap('Learn'),
              const SizedBox(width: 10),
              Tier(note.tier, kind: tierKind(note.tier)),
            ]),
            const SizedBox(height: 10),
            Text(note.title, key: const Key('note-title'), style: const TextStyle(fontSize: 27, letterSpacing: -.3, height: 1.25)),
            const SizedBox(height: 4),
            Text('explains ${seriesLine(note)}', style: const TextStyle(fontFamily: mono, fontSize: 11, color: caption)),
            const SizedBox(height: 14),
            for (final p in note.paragraphs) ...[
              ConstrainedBox(constraints: const BoxConstraints(maxWidth: 680), child: Text(p, style: bodyText.copyWith(fontSize: 14.5))),
              const SizedBox(height: 10),
            ],
            if (note.movesIt.isNotEmpty) ...[
              const SizedBox(height: 8),
              const Cap('What else moves it'),
              const SizedBox(height: 6),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 680),
                child: Text(sentence(note.movesIt), key: const Key('moves-it'), style: const TextStyle(fontSize: 13.5, height: 1.55, color: inkSoft)),
              ),
            ],
            if (note.sources.isNotEmpty) ...[
              const SizedBox(height: 18),
              const Cap('Sources'),
              const SizedBox(height: 6),
              for (final s in note.sources)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 680), child: SelectableText(s, style: smallCaption)),
                ),
            ],
          ]),
        ),
      );
}

/// The text with a capital first letter: "closed or heavy eyes…" → "Closed or heavy eyes…".
String sentence(String text) => text.isEmpty ? text : text[0].toUpperCase() + text.substring(1);
