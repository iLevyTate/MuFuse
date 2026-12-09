// Live › All data (023): every measure the headband gives, grouped, one calm row each: its plain
// name, the value now with its unit, your usual where there is one, the last 2 minutes, and the
// word against the last half hour. Words describe the signal, never the person (constitution II);
// blood oxygen and the beat-to-beat swing say "Experimental" (IX). An ear sensor counts only in
// the seconds it reads clean (018); otherwise its rows say so and show no number.

import 'package:material_ui/material_ui.dart';

import 'measures.dart';
import 'monitor_charts.dart';
import 'monitor_head.dart';
import 'monitor_live.dart' show liveCap;
import 'monitor_parts.dart';
import 'monitor_state.dart';
import 'theme.dart';

const notCleanText = 'not clean right now';

/// What a row's caption says about your usual: "your usual 59–68 bpm · within".
String? usualCaption(Measure m, double? value, (double, double)? range) {
  if (range == null) return null;
  final w = usualWord(value, range);
  return 'your usual ${m.rangeText(range)}${w == null ? '' : ' · $w'}';
}

class LiveAllData extends StatelessWidget {
  const LiveAllData({super.key, required this.state, required this.onMark, this.onWrite});
  final MonitorState state;
  final Future<String?> Function(String label) onMark;
  final VoidCallback? onWrite; // opens the note box (019)

  @override
  Widget build(BuildContext context) {
    final waiting = state.connected ? (state.frames.isEmpty && state.seconds.isEmpty ? noSignalText : null) : noEngineText;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      PageHead(cap: liveCap(state), headline: state.headline, trailing: MarkButtons(onMark: onMark, onWrite: onWrite, ready: state.connected && state.seconds.isNotEmpty), trailingTop: onWrite == null ? 40 : 4),
      Expanded(
        child: waiting != null
            ? MCard(child: WaitLine(waiting))
            : SingleChildScrollView(
                key: const Key('all-data'),
                child: LayoutBuilder(builder: (context, box) {
                  final groups = measureGroups;
                  final Map<String, MeasureGroup> by = {for (final g in groups) g.lane: g};
                  final left = [by['FOREHEAD']!, by['EARS']!, by['HEART']!, by['EYES']!, by['BLOOD OXYGEN']!];
                  final right = [by['AF7']!, by['AF8']!, by['TP9']!, by['TP10']!, by['MOVEMENT']!, by['HEADBAND']!];
                  // the right column's cards have no word against the last 30 min: no heading for it
                  Widget column(List<MeasureGroup> gs, {bool words = true}) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        _Heads(words: words),
                        for (final g in gs) ...[_GroupCard(state: state, group: g), const SizedBox(height: 12)],
                      ]);
                  if (box.maxWidth < 900) return column([...left, ...right]);
                  return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Expanded(child: column(left)),
                    const SizedBox(width: 16),
                    Expanded(child: column(right, words: false)),
                  ]);
                }),
              ),
      ),
    ]);
  }
}

/// The widths of a row's columns at a card's inner width: narrower cards give the name the room.
(double value, double spark, double word) _widths(double inner) =>
    inner < 500 ? (74, 80, 98) : (84, (inner * .26).clamp(72.0, 170.0), 100);

/// The captions over the columns: what each one is.
class _Heads extends StatelessWidget {
  const _Heads({this.words = true});
  final bool words;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(19, 0, 19, 8),
        child: LayoutBuilder(builder: (context, box) {
          final (value, spark, word) = _widths(box.maxWidth);
          return Row(children: [
            const Expanded(child: SizedBox()),
            const SizedBox(width: 12),
            SizedBox(width: value, child: const Align(alignment: Alignment.centerRight, child: Cap('Now'))),
            const SizedBox(width: 12),
            SizedBox(width: spark, child: const Cap('Last 2 min')),
            const SizedBox(width: 12),
            SizedBox(width: word, child: words ? const Cap('vs last 30 min') : null),
          ]);
        }),
      );
}

class _GroupCard extends StatelessWidget {
  const _GroupCard({required this.state, required this.group});
  final MonitorState state;
  final MeasureGroup group;

  @override
  Widget build(BuildContext context) {
    final sensor = group.sensor;
    final notClean = sensor != null && !isForehead(sensor) && !state.sensorClean(sensor);
    // a group that is all experimental says so once, on its heading (ux 030)
    final allExperimental = group.measures.isNotEmpty && group.measures.every((m) => m.experimental);
    return MCard(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 6),
      child: LayoutBuilder(builder: (context, box) {
        final widths = _widths(box.maxWidth);
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          CardHead(
            group.title,
            trailing: notClean
                ? Text(notCleanText, key: Key('not-clean-$sensor'), style: const TextStyle(fontSize: minSans, color: caption))
                : allExperimental
                    ? const Tier('Experimental', kind: TierKind.experimental)
                    : null,
          ),
          if (group.note != null) ...[const SizedBox(height: 3), Text(group.note!, style: smallCaption)],
          const SizedBox(height: 4),
          for (final (i, m) in group.measures.indexed)
            _MeasureRow(state: state, measure: m, widths: widths, first: i == 0, blank: notClean, tierOnRow: !allExperimental),
          if (group.lane == 'HEADBAND')
            for (final s in const ['AF7', 'AF8', 'TP9', 'TP10']) _ContactRow(state: state, sensor: s, widths: widths),
        ]);
      }),
    );
  }
}

/// One row: the name (and your usual, or a note, under it), the value now, the last 2 minutes, and
/// the word against the last half hour.
class _Row extends StatelessWidget {
  const _Row({
    super.key,
    required this.name,
    required this.value,
    required this.spark,
    required this.widths,
    this.sparkKey,
    this.caption,
    this.word,
    this.experimental = false,
    this.first = false,
    this.valueColour = ink,
    this.valueStyle,
  });
  final String name;
  final String? caption;
  final String value;
  final CustomPainter spark;
  final Key? sparkKey;
  final String? word;
  final bool experimental;
  final bool first;
  final (double, double, double) widths;
  final Color valueColour;
  final TextStyle? valueStyle;

  @override
  Widget build(BuildContext context) {
    final (valueW, sparkW, wordW) = widths;
    return Container(
      constraints: const BoxConstraints(minHeight: 40),
      padding: const EdgeInsets.symmetric(vertical: 6),
      decoration: first ? null : const BoxDecoration(border: Border(top: BorderSide(color: hairline))),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Wrap(spacing: 8, runSpacing: 3, crossAxisAlignment: WrapCrossAlignment.center, children: [
              Text(name, style: const TextStyle(fontSize: 13, color: ink, height: 1.3)),
              if (experimental) const Tier('Experimental', kind: TierKind.experimental),
            ]),
            if (caption != null) Text(caption!, style: smallCaption),
          ]),
        ),
        const SizedBox(width: 12),
        SizedBox(
          width: valueW,
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: valueStyle ?? TextStyle(fontFamily: mono, fontSize: 13, color: valueColour),
          ),
        ),
        const SizedBox(width: 12),
        SizedBox(width: sparkW, height: 24, child: CustomPaint(key: sparkKey, painter: spark)),
        const SizedBox(width: 12),
        SizedBox(width: wordW, child: Text(word ?? '', style: const TextStyle(fontSize: 12, color: inkSoft))),
      ]),
    );
  }
}

class _MeasureRow extends StatelessWidget {
  const _MeasureRow({required this.state, required this.measure, required this.widths, this.first = false, this.blank = false, this.tierOnRow = true});
  final MonitorState state;
  final Measure measure;
  final (double, double, double) widths;
  final bool first;
  final bool blank; // an ear sensor that is not clean now: no number
  final bool tierOnRow; // false when the group's heading says "Experimental" for all of it

  @override
  Widget build(BuildContext context) {
    final m = measure;
    final mark = m.shape == Shape.mark;
    final value = blank ? null : (mark ? state.marked(m.id) : state.latest(m.id));
    final range = state.usual?[m.id];
    final colour = m.band == null ? ink : bandColours[m.band]!;
    return _Row(
      key: Key('row-${m.id}'),
      name: m.name,
      caption: usualCaption(m, value, range) ?? m.note,
      value: m.format(value),
      valueColour: m.band == null ? ink : colour,
      sparkKey: Key('spark-${m.id}'),
      spark: SeriesSparkPainter(frames: state.frames, series: m.id, usual: range, colour: colour, mark: mark, least: m.least),
      word: state.halfHour(m.id),
      experimental: tierOnRow && m.experimental,
      first: first,
      widths: widths,
    );
  }
}

const _places = {'AF7': 'left forehead', 'AF8': 'right forehead', 'TP9': 'behind the left ear', 'TP10': 'behind the right ear'};

/// A sensor's contact: its word now, coloured by signal quality, and its last 2 minutes.
class _ContactRow extends StatelessWidget {
  const _ContactRow({required this.state, required this.sensor, required this.widths});
  final MonitorState state;
  final String sensor;
  final (double, double, double) widths;

  @override
  Widget build(BuildContext context) {
    final counts = state.counts(sensor);
    final colour = sensorColour(sensor, state.contact(sensor), counts);
    return _Row(
      key: Key('contact-$sensor'),
      name: '$sensor contact',
      caption: _places[sensor],
      value: sensorWord(sensor, state.contact(sensor), counts),
      valueStyle: TextStyle(fontSize: 12, color: colour),
      spark: ContactStripPainter(state.seconds, (s) => sensorColour(sensor, s.contact[sensor], s.counts(sensor))),
      widths: widths,
    );
  }
}
