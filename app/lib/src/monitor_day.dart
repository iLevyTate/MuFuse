// Look back's Day (019): the whole day on one line across its sittings, the gaps between them
// left empty. Lanes from top to bottom: you (notes, check-ins, marks), signal quality, the rhythms
// of the forehead or the ears against your usual (or any one measure, chosen with Show: 023), heart,
// blood oxygen (Experimental) and events.
// A note opens a small card with its words, exactly as written, and the signal around it in words
// about the signal, never about the person. The day steps one at a time; a sitting still opens on
// its own in Look back.

import 'package:flutter/material.dart';

import 'measures.dart';
import 'monitor_charts.dart';
import 'monitor_lookback.dart' show monthNames, weekdayNames;
import 'monitor_paint.dart';
import 'monitor_parts.dart';
import 'monitor_state.dart';
import 'theme.dart';

DateTime? _parse(String date) => DateTime.tryParse(date);

/// "Tuesday 14 November".
String dayTitle(String date) {
  final d = _parse(date);
  return d == null ? date : '${weekdayNames[d.weekday - 1]} ${d.day} ${monthNames[d.month - 1]}';
}

/// "Tue 14 Nov", for the way to a nearby day.
String shortDay(String date) {
  final d = _parse(date);
  return d == null ? date : '${weekdayNames[d.weekday - 1].substring(0, 3)} ${d.day} ${monthNames[d.month - 1].substring(0, 3)}';
}

/// "2026-03-07": a day on this machine's calendar, as the engine names days.
String dateOf(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// "45 minutes", "2 h 10 min".
String spanText(double seconds) {
  final minutes = (seconds / 60).round();
  if (minutes < 60) return '$minutes ${minutes == 1 ? 'minute' : 'minutes'}';
  final m = minutes % 60;
  return m == 0 ? '${minutes ~/ 60} h' : '${minutes ~/ 60} h $m min';
}

String _count(int n, String one) => '$n $one${n == 1 ? '' : 's'}';

/// "2 h 10 min recorded · 3 sessions · 3 notes · 4 check-ins · 2 marks": what the day holds.
String daySummary(Day d) => [
      '${spanText(d.recorded)} recorded',
      if (d.sessions.isNotEmpty) _count(d.sessions.length, 'session'),
      if (d.notes.isNotEmpty) _count(d.notes.length, 'note'),
      if (d.checkins.isNotEmpty) _count(d.checkins.length, 'check-in'),
      if (d.marks.isNotEmpty) _count(d.marks.length, 'mark'),
    ].join(' · ');

String _signed(double v) => '${v < 0 ? '−' : '+'}${v.abs().toStringAsFixed(2)}';

/// The signal in the 5 minutes around `t`, a line per measure: against the usual range where there
/// is one ("alpha above your usual · theta within"), else the value. Empty with no reading then.
List<(String, String)> noteLines(Day d, double t) {
  final v = around(d.minutes, t);
  final usual = d.usual;
  String? rhythms(String prefix) {
    final parts = <String>[];
    var said = false; // "your usual" once, on the first comparison
    for (final band in const ['alpha', 'theta', 'beta']) {
      final x = v['$prefix${band}_share'];
      if (x == null) continue;
      final w = usualWord(x, usual?['$prefix${band}_share']);
      if (w == null) {
        parts.add('$band ${percent(x)}');
      } else {
        parts.add('$band $w${said ? '' : ' your usual'}');
        said = true;
      }
    }
    return parts.isEmpty ? null : parts.join(' · ');
  }

  final heart = v['hr_bpm'];
  final heartWord = heart == null ? null : usualWord(heart, usual?['hr_bpm']);
  final far = v['hbo_far'], near = v['hbo_near'];
  return [
    if (rhythms('') case final r?) ('Forehead', r),
    if (rhythms('ears_') case final r?) ('Behind the ears', r),
    if (heart != null) ('Heart', '${heart.round()} bpm${heartWord == null ? '' : ', $heartWord your usual'}'),
    if (far != null || near != null)
      ('Blood oxygen', '${[if (far != null) 'far ${_signed(far)}', if (near != null) 'near ${_signed(near)}'].join(' · ')}, relative'),
  ];
}

class DayPage extends StatefulWidget {
  const DayPage({super.key, required this.day, this.connected = true, this.onDay, this.onSession, this.today});
  final Day? day;
  final bool connected;
  final ValueChanged<String?>? onDay; // a date to show; null: today
  final ValueChanged<int>? onSession; // opens one sitting in Look back
  final String? today; // today on this machine (YYYY-MM-DD); the clock's when null

  @override
  State<DayPage> createState() => _DayPageState();
}

class _DayPageState extends State<DayPage> {
  bool _ears = false; // the rhythms lane shows the ears
  String? _show; // the measure the rhythms lane shows instead of the rhythms (023)
  int? _pinned; // the note whose card was clicked open
  int? _hover; // the note under the pointer

  @override
  void didUpdateWidget(DayPage old) {
    super.didUpdateWidget(old);
    if (old.day?.date != widget.day?.date) {
      _pinned = null;
      _hover = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.day;
    if (d == null) {
      return Center(
        child: Text(
          widget.connected ? 'Looking back…' : 'Look back needs the engine running.',
          style: const TextStyle(fontSize: 15, color: inkSoft),
        ),
      );
    }
    final today = widget.today ?? dateOf(DateTime.now());
    final head = PageHead(
      cap: d.date == today ? 'Your day · today' : 'Your day',
      headline: Headline(
        dayTitle(d.date),
        '',
        '',
        d.isEmpty ? 'Sessions you record and notes you write show here, on one line.' : '${daySummary(d)}.${d.notes.isEmpty ? '' : ' Hover or click a note to see the signal around it.'}',
      ),
      // what the rhythms lane draws: the rhythms of the forehead or the ears, or one measure (023)
      trailing: d.isEmpty ? null : _lane(),
      beside: Row(mainAxisSize: MainAxisSize.min, children: [
        MButton('‹ previous day', key: const Key('previous-day'), ghost: true, small: true, onPressed: _go(d.previous)),
        const SizedBox(width: 6),
        MButton('next day ›', key: const Key('next-day'), ghost: true, small: true, onPressed: _go(d.next)),
        const SizedBox(width: 6),
        MButton('Today', key: const Key('today'), ghost: true, small: true, onPressed: d.date == today ? null : () => widget.onDay?.call(null)),
      ]),
    );
    if (d.isEmpty) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        head,
        Expanded(
          child: Center(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Text('Nothing recorded on this day', key: Key('day-empty'), style: TextStyle(fontSize: 17, color: inkSoft)),
              if (d.previous != null || d.next != null) ...[
                const SizedBox(height: 8),
                const Text('The nearest days with something in them:', style: smallCaption),
                const SizedBox(height: 14),
                Row(mainAxisSize: MainAxisSize.min, children: [
                  if (d.previous != null) MButton('‹ ${shortDay(d.previous!)}', key: const Key('nearest-previous'), onPressed: _go(d.previous)),
                  if (d.previous != null && d.next != null) const SizedBox(width: 10),
                  if (d.next != null) MButton('${shortDay(d.next!)} ›', key: const Key('nearest-next'), onPressed: _go(d.next)),
                ]),
              ],
            ]),
          ),
        ),
      ]);
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      head,
      Expanded(
        child: MCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _legend(),
            const SizedBox(height: 8),
            Expanded(child: _timeline(d)),
          ]),
        ),
      ),
      const SizedBox(height: 14),
      _sessions(d),
    ]);
  }

  VoidCallback? _go(String? date) => date == null || widget.onDay == null ? null : () => widget.onDay!(date);

  Widget _legend() {
    const style = TextStyle(fontFamily: mono, fontSize: minMono, color: caption);
    Widget item(Widget glyph, String text) =>
        Row(mainAxisSize: MainAxisSize.min, children: [glyph, const SizedBox(width: 5), Text(text, style: style)]);
    return Row(children: [
      const SizedBox(width: DayPainter.x0),
      Expanded(
        child: Align(
          alignment: Alignment.centerLeft,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              item(const GlyphMark(Glyph.flag, colour: ink, size: 9), 'your notes'),
              const SizedBox(width: 14),
              item(const GlyphMark(Glyph.dot, colour: ink, size: 7), 'check-ins'),
              const SizedBox(width: 14),
              item(const GlyphMark(Glyph.diamond, colour: accent, size: 8), 'mark'),
              const SizedBox(width: 14),
              item(GlyphMark(Glyph.bar, colour: accent.withValues(alpha: .7), size: 12), 'observation'),
              const SizedBox(width: 14),
              const Text('shaded = your usual · hatched = no reading', style: style),
            ]),
          ),
        ),
      ),
    ]);
  }

  Widget _lane() => Row(mainAxisSize: MainAxisSize.min, children: [
        ShowPicker(selected: _show, onSelect: (id) => setState(() => _show = id)),
        if (_show == null) ...[
          const SizedBox(width: 8),
          Segments<bool>(
            key: const Key('day-rhythms'),
            values: const [false, true],
            label: (ears) => ears ? 'Behind the ears' : 'Forehead',
            selected: _ears,
            onSelect: (ears) => setState(() => _ears = ears),
            small: true,
          ),
        ],
      ]);

  Widget _timeline(Day d) => LayoutBuilder(builder: (context, box) {
        final size = box.biggest;
        final open = _pinned ?? _hover;
        final painter = DayPainter(d, ears: _ears, lit: open, measure: _show == null ? null : measureOf(_show!));
        final hits = painter.noteHits(size);
        Rect? at;
        for (final (rect, i) in hits) {
          if (i == open) at = rect;
        }
        return Stack(clipBehavior: Clip.none, children: [
          Positioned.fill(
            child: GestureDetector(
              onTap: () => setState(() => _pinned = null),
              child: CustomPaint(key: const Key('day-timeline'), painter: painter),
            ),
          ),
          for (final (i, (rect, text)) in painter.hovers(size).indexed)
            Positioned.fromRect(rect: rect, child: Tooltip(key: Key('hover-$i'), message: text, child: const SizedBox.expand())),
          for (final (rect, i) in hits)
            Positioned.fromRect(
              rect: rect,
              child: MouseRegion(
                cursor: SystemMouseCursors.click,
                onEnter: (_) => setState(() => _hover = i),
                onExit: (_) => setState(() => _hover = _hover == i ? null : _hover),
                child: GestureDetector(
                  key: Key('note-flag-$i'),
                  behavior: HitTestBehavior.opaque,
                  onTap: () => setState(() => _pinned = _pinned == i ? null : i),
                ),
              ),
            ),
          if (open != null && at != null && open < painter.notes.length)
            Positioned(
              left: (at.left - 8).clamp(0.0, (size.width - NoteCard.width).clamp(0.0, double.infinity)),
              top: at.bottom + 6,
              child: NoteCard(
                note: painter.notes[open],
                lines: noteLines(d, painter.notes[open].t),
                onClose: _pinned == open ? () => setState(() => _pinned = null) : null,
              ),
            ),
        ]);
      });

  Widget _sessions(Day d) => MCard(
        padding: const EdgeInsets.fromLTRB(18, 10, 18, 10),
        child: Row(children: [
          const Cap('Sessions'),
          const SizedBox(width: 16),
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(children: [
                if (d.sessions.isEmpty) const Text('No sessions this day: only notes.', style: smallCaption),
                for (final (i, s) in d.sessions.indexed) ...[
                  if (i > 0) const SizedBox(width: 8),
                  MButton(
                    '${clockOf(s.started)} – ${s.ended == null ? 'now' : clockOf(s.ended!)}'
                    '${s.ended == null ? '' : ' · ${spanText(s.ended! - s.started)}'}  ›',
                    key: Key('day-session-${s.id}'),
                    ghost: true,
                    small: true,
                    onPressed: widget.onSession == null ? null : () => widget.onSession!(s.id),
                  ),
                ],
              ]),
            ),
          ),
        ]),
      );
}

/// "Show": what the Day's rhythms lane draws. The rhythms (theta, alpha and beta) by default; or
/// any one measure the minutes hold, picked from its group (023).
class ShowPicker extends StatelessWidget {
  const ShowPicker({super.key, required this.selected, required this.onSelect});
  final String? selected; // a measure id; null: the rhythms
  final ValueChanged<String?> onSelect;

  static final _item = MenuItemButton.styleFrom(
    foregroundColor: ink,
    textStyle: const TextStyle(fontFamily: sans, fontSize: 13),
    padding: const EdgeInsets.symmetric(horizontal: 14),
    minimumSize: const Size(0, 32),
    visualDensity: const VisualDensity(vertical: -3),
  );
  static final _menu = MenuStyle(
    backgroundColor: const WidgetStatePropertyAll(sheet),
    surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
    shadowColor: const WidgetStatePropertyAll(scrim),
    elevation: const WidgetStatePropertyAll(8),
    side: WidgetStatePropertyAll(BorderSide(color: paper(.12))),
    shape: const WidgetStatePropertyAll(RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(12)))),
    padding: const WidgetStatePropertyAll(EdgeInsets.symmetric(vertical: 6)),
  );

  Widget _label(Measure m) => Row(mainAxisSize: MainAxisSize.min, children: [
        Text(m.name),
        if (m.experimental) ...[const SizedBox(width: 8), const Tier('Experimental', kind: TierKind.experimental)],
      ]);

  @override
  Widget build(BuildContext context) => MenuAnchor(
        style: _menu,
        alignmentOffset: const Offset(0, 4),
        menuChildren: [
          MenuItemButton(
            key: const Key('show-rhythms'),
            style: _item,
            onPressed: () => onSelect(null),
            child: const Text('Rhythms: theta, alpha and beta'),
          ),
          for (final g in measureGroups)
            SubmenuButton(
              key: Key('show-group-${g.title}'),
              style: _item,
              menuStyle: _menu,
              menuChildren: [
                for (final m in g.measures)
                  MenuItemButton(key: Key('show-${m.id}'), style: _item, onPressed: () => onSelect(m.id), child: _label(m)),
              ],
              child: Text(g.title),
            ),
        ],
        builder: (context, menu, _) => MButton(
          'Show: ${selected == null ? 'Rhythms' : fullName(selected!)}',
          key: const Key('day-show'),
          small: true,
          leading: const Icon(Icons.expand_more_rounded, size: 14, color: inkSoft),
          onPressed: () => menu.isOpen ? menu.close() : menu.open(),
        ),
      );
}

/// A note opened on the Day: its time and words, exactly as written, and the signal in the five
/// minutes around it, described against your usual.
class NoteCard extends StatelessWidget {
  const NoteCard({super.key, required this.note, required this.lines, this.onClose});
  final JournalNote note;
  final List<(String, String)> lines;
  final VoidCallback? onClose; // shown when the card was clicked open

  static const width = 380.0;

  @override
  Widget build(BuildContext context) => Container(
        key: const Key('note-card'),
        width: width,
        padding: const EdgeInsets.fromLTRB(18, 14, 14, 16),
        decoration: BoxDecoration(
          color: sheet,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: paper(.12)),
          boxShadow: const [BoxShadow(color: scrim, blurRadius: 24, offset: Offset(0, 8))],
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Row(children: [
            Text(clockOf(note.t), style: const TextStyle(fontFamily: mono, fontSize: 11.5, color: caption)),
            if (note.tags.isNotEmpty) ...[
              const SizedBox(width: 10),
              Flexible(child: Text(note.tags.join(' · '), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11.5, color: accentText))),
            ],
            const Spacer(),
            if (onClose != null)
              SizedBox(
                width: 24,
                height: 24,
                child: IconButton(
                  key: const Key('note-card-close'),
                  onPressed: onClose,
                  tooltip: 'Close',
                  padding: EdgeInsets.zero,
                  iconSize: 15,
                  icon: const Icon(Icons.close_rounded, color: inkSoft),
                ),
              ),
          ]),
          const SizedBox(height: 6),
          Text(note.text, key: const Key('note-text'), style: const TextStyle(fontSize: 14, height: 1.45, color: ink)),
          const SizedBox(height: 14),
          const Cap('The 5 minutes around it'),
          const SizedBox(height: 8),
          if (lines.isEmpty) const Text('No reading in the 5 minutes around it.', key: Key('note-no-reading'), style: smallCaption),
          for (final (label, text) in lines)
            Padding(
              padding: const EdgeInsets.only(bottom: 5),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                SizedBox(width: 108, child: Text(label, style: const TextStyle(fontSize: 12, color: caption, height: 1.4))),
                Expanded(child: Text(text, style: const TextStyle(fontSize: 12.5, color: inkBody, height: 1.4))),
                if (label == 'Blood oxygen') ...[const SizedBox(width: 6), const Tier('Experimental', kind: TierKind.experimental)],
              ]),
            ),
        ]),
      );
}
