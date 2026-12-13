// Look back (015 decision 18; mockups/look-back.png, lookback.html): one session, the person's
// check-ins first, then quality, heart and alpha against the usual range, then events. It says what
// was left out, sums up as time below / within / above usual (no score), and lists the moments
// marked "doesn't match how I feel".

import 'package:material_ui/material_ui.dart';

import 'monitor_charts.dart';
import 'monitor_live.dart' show TimelineLegend;
import 'monitor_paint.dart';
import 'monitor_parts.dart';
import 'monitor_state.dart';
import 'theme.dart';

const weekdayNames = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
const monthNames = [
  'January', 'February', 'March', 'April', 'May', 'June',
  'July', 'August', 'September', 'October', 'November', 'December',
];

DateTime _local(double t) => DateTime.fromMillisecondsSinceEpoch((t * 1000).round());

/// "Wednesday 25 November · 12:00 – 12:52" ("– now" while it runs).
String sessionDate(Lookback l) {
  final d = _local(l.started);
  return '${weekdayNames[d.weekday - 1]} ${d.day} ${monthNames[d.month - 1]} · ${clockOf(l.started)} – '
      '${l.ended == null ? 'now' : clockOf(l.ended!)}';
}

/// "4 min 10 s", "8 s".
String duration(double seconds) {
  final whole = seconds.round();
  final m = whole ~/ 60, s = whole % 60;
  if (m == 0) return '$s s';
  return s == 0 ? '$m min' : '$m min $s s';
}

Headline lookbackHeadline(Lookback l) {
  final minutes = ((l.end - l.started) / 60).round();
  final at = '$minutes ${minutes == 1 ? 'minute' : 'minutes'} at your desk. ';
  final k = l.checkins.length;
  final more = l.leftOut <= 0
      ? 'Nothing was left out of the readings.'
      : '${duration(l.leftOut)} left out of the readings. Nothing is filled in over those gaps.';
  if (k == 0) return Headline(at, 'No check-ins', ' this time.', more);
  return Headline('${at}You checked in ', k == 1 ? 'once' : '$k times', '.', more);
}

/// What the signal showed in the minute of `t`, against the usual range when it is known.
String describeMoment(Lookback l, double t) {
  Minute? minute;
  for (final m in l.minutes) {
    if (m.t <= t && t < m.t + 60) minute = m;
  }
  if (minute == null || minute.nGood == 0) return 'no reading at that moment';
  final parts = <String>[];
  final alpha = minute.values['alpha_above']; // 039: the compared alpha
  final heart = minute.values['hr_bpm'];
  final usual = l.usual;
  if (alpha != null) {
    final w = usualWord(alpha, usual?['alpha_above']);
    parts.add(w == null ? 'alpha ${timesBackground(alpha)} the background' : 'alpha ${usualPhrase(w)}');
  }
  if (heart != null) {
    final w = usualWord(heart, usual?['hr_bpm']);
    parts.add(w == null ? 'heart rate ${heart.round()} bpm' : 'heart rate ${usualPhrase(w)}');
  }
  if (parts.isEmpty) return 'no reading at that moment';
  final text = parts.join(' · ');
  return text[0].toUpperCase() + text.substring(1);
}

class LookbackPage extends StatelessWidget {
  const LookbackPage({super.key, required this.lookback, this.connected = true, this.patterns, this.onPrevious, this.onNext, this.onDay});
  final Lookback? lookback;
  final bool connected;
  final Patterns? patterns;
  final VoidCallback? onPrevious; // null: no older session
  final VoidCallback? onNext; // null: this is the newest
  final VoidCallback? onDay; // back to the whole day (019); no button when null

  @override
  Widget build(BuildContext context) {
    final l = lookback;
    if (l == null) {
      return Center(
        child: Text(
          connected ? 'Looking back…' : 'Look back needs the engine running.',
          style: const TextStyle(fontSize: 15, color: inkSoft),
        ),
      );
    }
    final painter = LookbackPainter(TimelineData.of(l));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      // the sessions' way back and forth sits by the date, not in the top bar (ux pass B1)
      PageHead(
        cap: sessionDate(l),
        headline: lookbackHeadline(l),
        beside: Row(mainAxisSize: MainAxisSize.min, children: [
          if (onDay != null) ...[
            MButton('‹ the whole day', key: const Key('back-to-day'), small: true, onPressed: onDay),
            const SizedBox(width: 14),
          ],
          MButton('‹ previous', key: const Key('previous'), ghost: true, small: true, onPressed: onPrevious),
          const SizedBox(width: 6),
          MButton('next ›', key: const Key('next'), ghost: true, small: true, onPressed: onNext),
        ]),
      ),
      Expanded(
        child: MCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const Padding(
              padding: EdgeInsets.only(left: 96),
              child: Align(alignment: Alignment.centerLeft, child: FittedBox(fit: BoxFit.scaleDown, child: TimelineLegend(usual: true))),
            ),
            const SizedBox(height: 6),
            Expanded(child: TimelineView(key: const Key('lookback'), painter: painter, hovers: painter.hovers)),
          ]),
        ),
      ),
      const SizedBox(height: 14),
      SizedBox(
        height: 236,
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Expanded(flex: 392, child: ComparedCard(lookback: l)),
          const SizedBox(width: 16),
          Expanded(flex: 400, child: PatternsCard(patterns: patterns)),
          const SizedBox(width: 16),
          Expanded(flex: 392, child: MismatchCard(lookback: l)),
        ]),
      ),
    ]);
  }
}

/// "Time compared with your usual": minutes below / within / above, and no score.
class ComparedCard extends StatelessWidget {
  const ComparedCard({super.key, required this.lookback});
  final Lookback lookback;

  @override
  Widget build(BuildContext context) {
    final l = lookback;
    return MCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Cap('Time compared with your usual'),
        const SizedBox(height: 8),
        if (l.usual == null) ...[
          Text(l.progress.learning, style: const TextStyle(fontSize: 13.5)),
          const SizedBox(height: 6),
          const Text('Until your usual is known, nothing is compared.', style: TextStyle(fontSize: 12, color: inkSoft)),
          const Spacer(),
        ] else
          Expanded(
            child: Column(mainAxisAlignment: MainAxisAlignment.start, children: [
              const ComparedKey(),
              const SizedBox(height: 4),
              for (final (series, name) in const [
                ('hr_bpm', 'Heart rate'),
                ('alpha_above', 'Alpha'),
                ('blinks_per_min', 'Blinks'),
              ])
                _row(name, l.compared[series], blinks: series == 'blinks_per_min'),
            ]),
          ),
        const Text('Counted in minutes. No score. Your usual comes only from your own past sessions.', key: Key('no-score'), style: smallCaption),
      ]),
    );
  }

  Widget _row(String name, Map<String, int>? counts, {bool blinks = false}) {
    final below = counts?['below'] ?? 0, within = counts?['within'] ?? 0, above = counts?['above'] ?? 0;
    final total = below + within + above;
    final words = blinks
        ? '$below fewer · $within within · $above more'
        : '$below below · $within within · $above above';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(children: [
        SizedBox(width: 90, child: Text(name, style: const TextStyle(fontSize: 12.5))),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SizedBox(
              height: 8,
              child: CustomPaint(size: Size.infinite, painter: ComparedBar(below, within, above)),
            ),
            const SizedBox(height: 3),
            Text(total == 0 ? 'no counted minutes' : words, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: minSans, color: caption)),
          ]),
        ),
      ]),
    );
  }
}

/// The colours of the time-compared bars, in their order.
final comparedColours = [paper(.18), paper(.55), accent];

/// "below · within · above" with a swatch each (ux pass B3).
class ComparedKey extends StatelessWidget {
  const ComparedKey({super.key});

  @override
  Widget build(BuildContext context) => Row(key: const Key('compared-key'), children: [
        const SizedBox(width: 100),
        for (final (i, word) in const ['below', 'within', 'above'].indexed) ...[
          if (i > 0) const SizedBox(width: 12),
          Container(width: 10, height: 6, decoration: BoxDecoration(color: comparedColours[i], borderRadius: BorderRadius.circular(3))),
          const SizedBox(width: 5),
          Text(word, style: const TextStyle(fontSize: minSans, color: caption)),
        ],
      ]);
}

/// Minutes below, within and above the usual range, end to end in one rounded bar.
class ComparedBar extends CustomPainter {
  ComparedBar(this.below, this.within, this.above);
  final int below, within, above;

  @override
  void paint(Canvas canvas, Size size) {
    final whole = RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(size.height / 2));
    canvas.save();
    canvas.clipRRect(whole);
    canvas.drawRect(Offset.zero & size, fill(paper(.06)));
    final total = below + within + above;
    if (total > 0) {
      var x = 0.0;
      for (final (n, colour) in [(below, comparedColours[0]), (within, comparedColours[1]), (above, comparedColours[2])]) {
        final w = size.width * n / total;
        canvas.drawRect(Rect.fromLTWH(x, 0, w, size.height), fill(colour));
        x += w;
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(ComparedBar old) => old.below != below || old.within != within || old.above != above;
}

/// "Patterns · random check-ins only" over the last 60 days (015 decision 30): each with its n and
/// effect in points, and each a hypothesis.
class PatternsCard extends StatelessWidget {
  const PatternsCard({super.key, this.patterns});
  final Patterns? patterns; // null until the engine has answered

  @override
  Widget build(BuildContext context) {
    final p = patterns;
    return MCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Cap('Patterns · random check-ins only'),
        const SizedBox(height: 10),
        Expanded(
          child: SingleChildScrollView(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (p == null || p.rows.isEmpty)
                Text(
                  p == null ? 'Patterns appear after a few weeks of random check-ins.' : p.empty,
                  key: const Key('patterns-empty'),
                  style: const TextStyle(fontSize: 13.5, height: 1.5),
                ),
              for (final row in p?.rows ?? const <Pattern>[])
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Expanded(child: Text(row.sentence, style: const TextStyle(fontSize: 12.5, height: 1.5))),
                    const SizedBox(width: 8),
                    const Padding(padding: EdgeInsets.only(top: 2), child: Tier('Hypothesis')),
                  ]),
                ),
            ]),
          ),
        ),
        const SizedBox(height: 6),
        // the chip is on each pattern; the footnote keeps only its sentence (ux pass B4)
        const Text('Each one is a pattern to test, not a cause.', style: smallCaption),
      ]),
    );
  }
}

/// "Didn't match how you felt": the moments marked so, with what the signal showed then.
class MismatchCard extends StatelessWidget {
  const MismatchCard({super.key, required this.lookback});
  final Lookback lookback;

  @override
  Widget build(BuildContext context) {
    final marks = lookback.mismatches;
    return MCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Cap("Didn't match how you felt"),
        const SizedBox(height: 10),
        Expanded(
          child: SingleChildScrollView(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (marks.isEmpty)
                const Text(
                  "Nothing marked in this session. On Live, “Doesn't match how I feel” marks a moment when a reading seems wrong.",
                  style: TextStyle(fontSize: 12.5, color: inkSoft, height: 1.5),
                ),
              for (final m in marks)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Text.rich(
                    TextSpan(children: [
                      TextSpan(text: clockOf(m.t), style: const TextStyle(fontFamily: mono, fontSize: 11, color: caption)),
                      const TextSpan(text: '   '),
                      TextSpan(text: describeMoment(lookback, m.t)),
                    ]),
                    style: const TextStyle(fontSize: 13, height: 1.5),
                  ),
                ),
            ]),
          ),
        ),
        const Text(
          'Your account always wins. These help check whether a reading means what it seems to.',
          style: smallCaption,
        ),
      ]),
    );
  }
}
