// Writing a note (019): one small box, the same on the strip and in the monitor window. Enter
// saves (`journal_add`), Esc cancels, the check-in answers are optional tags. The note is the
// person's own words and is never re-worded. If it holds crisis wording, the engine's fixed reply
// (007) is shown in full beside the saved note and stays until it is closed.

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import 'checkin_panel.dart' show SendButton;
import 'monitor_parts.dart' show Cap, Glyph, GlyphMark;
import 'theme.dart';

/// The monitor window's note box (019): a small sheet over the window, opened by "Write a note"
/// or the `n` key.
class WriteSheet extends StatelessWidget {
  const WriteSheet({super.key, required this.onSave, required this.onClose, this.tags = const []});
  final SaveNote onSave;
  final VoidCallback onClose;
  final List<String> tags;

  @override
  Widget build(BuildContext context) => Container(
        key: const Key('write-sheet'),
        padding: const EdgeInsets.fromLTRB(22, 14, 14, 18),
        decoration: BoxDecoration(
          color: sheet,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: hairline),
          boxShadow: const [BoxShadow(color: scrim, blurRadius: 32, offset: Offset(0, 12))],
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          Row(children: [
            const Expanded(child: Cap('Write a note · kept with this moment')),
            IconButton(
              key: const Key('write-close'),
              onPressed: onClose,
              tooltip: 'Close (Esc)',
              iconSize: 17,
              icon: const Icon(Icons.close_rounded, color: inkSoft),
            ),
          ]),
          const SizedBox(height: 6),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: NoteComposer(onSave: onSave, onClose: onClose, tags: tags),
          ),
        ]),
      );
}

/// Saves a note: the reason it failed (null when it was kept) and the crisis reply, if any.
typedef SaveNote = Future<(String?, String?)> Function(String text, List<String> tags);

const writeHint = "What's on your mind, or what's happening?";

/// How long "Saved" shows before the box closes.
const savedFor = Duration(milliseconds: 1200);

class NoteComposer extends StatefulWidget {
  const NoteComposer({super.key, required this.onSave, required this.onClose, this.tags = const []});

  final SaveNote onSave;
  final VoidCallback onClose;
  final List<String> tags; // offered, never required

  @override
  State<NoteComposer> createState() => _NoteComposerState();
}

class _NoteComposerState extends State<NoteComposer> {
  final _text = TextEditingController();
  final _chosen = <String>{};
  bool _saving = false;
  bool _saved = false;
  String? _crisis;
  String? _error;
  Timer? _close;

  @override
  void dispose() {
    _close?.cancel();
    _text.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final text = _text.text.trim();
    if (text.isEmpty || _saving || _saved) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    final (error, crisis) = await widget.onSave(text, [for (final t in widget.tags) if (_chosen.contains(t)) t]);
    if (!mounted) return;
    setState(() {
      _saving = false;
      _error = error;
      _saved = error == null;
      _crisis = error == null ? crisis : null;
    });
    // a crisis reply stays until it is closed; otherwise "Saved" shows briefly
    if (error == null && crisis == null) {
      _close = Timer(savedFor, () {
        if (mounted) widget.onClose();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_saved) {
      // the tick is ink: green grades the signal only (constitution II)
      final saved = Row(key: const Key('note-saved'), mainAxisSize: MainAxisSize.min, children: const [
        GlyphMark(Glyph.tick, colour: ink, size: 10),
        SizedBox(width: 8),
        Text('Saved', style: TextStyle(fontSize: 14, color: ink)),
      ]);
      if (_crisis == null) return Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: saved);
      // the crisis reply first, its words exactly as sent, its lines as a list; the note's saving
      // comes after it, quietly (ux 030)
      return Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
          decoration: BoxDecoration(color: surfaceRaised, borderRadius: BorderRadius.circular(12)),
          child: Text.rich(crisisSpan(_crisis!), key: const Key('crisis'), style: const TextStyle(fontSize: 14, height: 1.55, color: inkReading)),
        ),
        const SizedBox(height: 8),
        const Text('Your note is saved.', key: Key('note-saved-quiet'), style: TextStyle(fontSize: 12, color: caption)),
        const SizedBox(height: 10),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton(
            key: const Key('crisis-close'),
            onPressed: widget.onClose,
            style: TextButton.styleFrom(
              foregroundColor: ink,
              backgroundColor: surface,
              shape: const StadiumBorder(),
              textStyle: const TextStyle(fontFamily: sans, fontSize: 13),
              padding: const EdgeInsets.symmetric(horizontal: 16),
              minimumSize: const Size(0, 34),
            ),
            child: const Text('Close'),
          ),
        ),
      ]);
    }
    return CallbackShortcuts(
      bindings: {const SingleActivator(LogicalKeyboardKey.escape): widget.onClose},
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        Container(
          padding: const EdgeInsets.fromLTRB(18, 6, 5, 6),
          decoration: const BoxDecoration(color: surface, borderRadius: BorderRadius.all(Radius.circular(20))),
          child: Row(children: [
            Expanded(
              child: TextField(
                key: const Key('note-field'),
                controller: _text,
                autofocus: true,
                minLines: 1,
                maxLines: 4,
                keyboardType: TextInputType.text, // Enter saves, it never starts a new line
                textInputAction: TextInputAction.done,
                style: const TextStyle(color: ink, fontSize: 14, height: 1.4),
                decoration: const InputDecoration.collapsed(hintText: writeHint, hintStyle: TextStyle(color: caption)),
                onSubmitted: (_) => _save(),
              ),
            ),
            const SizedBox(width: 8),
            SendButton(key: const Key('note-save'), onPressed: _save),
          ]),
        ),
        if (widget.tags.isNotEmpty) ...[
          const SizedBox(height: 10),
          Wrap(spacing: 6, runSpacing: 6, children: [for (final t in widget.tags) _tag(t)]),
        ],
        const SizedBox(height: 8),
        Text(
          _error != null ? 'Not saved ($_error). Your words are still here.' : 'Enter saves · Esc cancels · a word is optional',
          key: const Key('note-hint'),
          style: TextStyle(fontSize: 11.5, color: _error != null ? inkSoft : caption),
        ),
      ]),
    );
  }

  Widget _tag(String t) {
    final on = _chosen.contains(t);
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        key: Key('tag:$t'),
        onTap: () => setState(() => on ? _chosen.remove(t) : _chosen.add(t)),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 4),
          decoration: BoxDecoration(color: on ? accentWash : surface, borderRadius: BorderRadius.circular(99)),
          child: Text(t, style: TextStyle(fontSize: 12, color: on ? accentText : inkChip)),
        ),
      ),
    );
  }
}

/// The crisis reply as shown: each "- " line a bullet, the numbers to call in bold; the words are
/// the reply's own, unchanged (chat/crisis.py).
TextSpan crisisSpan(String reply) {
  final spans = <InlineSpan>[];
  final lines = reply.split('\n');
  for (final (i, line) in lines.indexed) {
    final item = line.startsWith('- ');
    final text = item ? line.substring(2) : line;
    if (item) spans.add(const TextSpan(text: '•  '));
    var at = 0;
    for (final m in RegExp(r'\b(988|911)\b').allMatches(text)) {
      spans.add(TextSpan(text: text.substring(at, m.start)));
      spans.add(TextSpan(text: m.group(0), style: const TextStyle(fontWeight: FontWeight.w600, color: ink)));
      at = m.end;
    }
    spans.add(TextSpan(text: text.substring(at)));
    if (i < lines.length - 1) spans.add(const TextSpan(text: '\n'));
  }
  return TextSpan(children: spans);
}
