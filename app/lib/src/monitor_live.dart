// Live (015 decisions 14-18): Overview (mockups/live-overview.png, overview2.html) and Signals
// (mockups/live-signals.png, live3.html). Words describe the signal against the person's usual
// range, never the person; the ear sensors are shown raw and never counted.

import 'package:flutter/material.dart';

import 'monitor_charts.dart';
import 'monitor_head.dart';
import 'monitor_paint.dart';
import 'monitor_parts.dart';
import 'monitor_state.dart';
import 'theme.dart';

const bandHz = {'delta': '2–4 Hz', 'theta': '4–8 Hz', 'alpha': '8–13 Hz', 'beta': '13–30 Hz', 'gamma': '30–40 Hz'};
const faintBandWords = {'delta': 'mostly eye movement here', 'gamma': 'mostly muscle here'};

String liveCap(MonitorState s) => 'Live · ${(s.elapsed / 60).floor()} min';

/// The word for a counted rhythm's share of the last 10 s against the usual range.
String bandWord(MonitorState s, String band) {
  final faint = faintBandWords[band];
  if (faint != null) return faint;
  if (s.usual == null) return 'learning your usual';
  return usualPhrase(usualWord(s.recentShare(band), s.usual!['${band}_share']));
}

// ---------------------------------------------------------------------------------------------
// Overview

class LiveOverview extends StatelessWidget {
  const LiveOverview({super.key, required this.state, required this.onMark});
  final MonitorState state;
  final Future<String?> Function(String label) onMark;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        PageHead(cap: liveCap(state), headline: state.headline, trailing: MarkButtons(onMark: onMark)),
        Expanded(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Expanded(flex: 470, child: SourceCard(state: state)),
            const SizedBox(width: 16),
            Expanded(
              flex: 730,
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                SizedBox(height: 232, child: RhythmsNowCard(state: state)),
                const SizedBox(height: 14),
                Expanded(child: TwoMinuteCard(state: state)),
              ]),
            ),
          ]),
        ),
      ]);
}

/// "Where it comes from": the head from above and a row per sensor with its raw trace.
class SourceCard extends StatelessWidget {
  const SourceCard({super.key, required this.state});
  final MonitorState state;

  @override
  Widget build(BuildContext context) {
    final pulse = state.last?.bpm != null;
    return MCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        CardHead('Where it comes from', trailing: note('seen from above')),
        Expanded(
          child: CustomPaint(
            key: const Key('head'),
            size: Size.infinite,
            painter: HeadPainter(
              sensors: SensorMark.all(state.contact),
              lit: pulse,
              note: 'nose at the top · dashed circles: roughly what each sensor hears',
            ),
          ),
        ),
        const SizedBox(height: 6),
        for (final (sensor, place) in const [
          ('AF7', 'left forehead'),
          ('AF8', 'right forehead'),
          ('TP9', 'behind left ear'),
          ('TP10', 'behind right ear'),
        ])
          _row(
            glyph: GlyphMark(Glyph.dot, colour: contactColour(state.contact(sensor)), dashed: !isCounted(sensor)),
            name: sensor,
            place: place,
            trace: MiniTracePainter(state.eeg, sensor, dim: !isCounted(sensor)),
            status: Text(
              sensorWord(sensor, state.contact(sensor)),
              key: Key('word-$sensor'),
              textAlign: TextAlign.right,
              maxLines: 1,
              style: TextStyle(
                fontSize: 11.5,
                color: !isCounted(sensor) && state.contact(sensor) == 'good' ? inkSoft : contactColour(state.contact(sensor)),
              ),
            ),
          ),
        _row(
          glyph: GlyphMark(Glyph.square, colour: pulse ? scopeGreen : inkFaint, hollow: true),
          name: 'Light',
          place: '4 detectors',
          trace: MiniTracePainter(state.ppg, 'ppg', span: 3, normalise: true, invert: true, width: 1.1),
          status: const Tier('Experimental', kind: TierKind.experimental),
        ),
      ]),
    );
  }

  Widget _row({required Widget glyph, required String name, required String place, required CustomPainter trace, required Widget status}) =>
      Container(
        height: 36,
        decoration: const BoxDecoration(border: Border(top: BorderSide(color: hairline))),
        child: Row(children: [
          SizedBox(width: 20, child: Center(child: glyph)),
          const SizedBox(width: 6),
          SizedBox(width: 40, child: Text(name, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500))),
          SizedBox(width: 100, child: Text(place, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11.5, color: caption))),
          Expanded(child: SizedBox(height: 24, child: CustomPaint(painter: trace))),
          const SizedBox(width: 10),
          SizedBox(width: 92, child: Align(alignment: Alignment.centerRight, child: status)),
        ]),
      );
}

/// "Brain rhythms · share of the last 10 s": five bars, delta and gamma faded.
class RhythmsNowCard extends StatelessWidget {
  const RhythmsNowCard({super.key, required this.state});
  final MonitorState state;

  @override
  Widget build(BuildContext context) => MCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          CardHead(
            'Brain rhythms · share of the last 10 s',
            trailing: note(state.usual != null ? 'shaded = your usual range' : state.progress.learning),
          ),
          const SizedBox(height: 8),
          for (final band in bands) _BandRow(state: state, band: band),
        ]),
      );
}

class _BandRow extends StatelessWidget {
  const _BandRow({required this.state, required this.band});
  final MonitorState state;
  final String band;

  @override
  Widget build(BuildContext context) {
    final faded = faintBandWords.containsKey(band);
    final value = state.recentShare(band);
    final range = faded ? null : state.usual?['${band}_share'];
    final colour = bandColours[band]!;
    final word = bandWord(state, band);
    final standsOut = word == 'above usual' || word == 'below usual';
    final row = SizedBox(
      height: 34,
      child: Row(children: [
        SizedBox(
          width: 112,
          child: Text.rich(TextSpan(children: [
            TextSpan(text: bandNames[band], style: const TextStyle(fontSize: 13.5)),
            TextSpan(text: '  ${bandHz[band]}', style: const TextStyle(fontFamily: mono, fontSize: 10, color: caption)),
          ]), maxLines: 1),
        ),
        const SizedBox(width: 10),
        Expanded(child: _Track(value: value, range: range, colour: colour, glow: band == 'alpha')),
        const SizedBox(width: 10),
        SizedBox(
          width: 44,
          child: Text(percent(value), textAlign: TextAlign.right, style: TextStyle(fontFamily: mono, fontSize: 13, color: colour)),
        ),
        const SizedBox(width: 10),
        SizedBox(
          width: 160,
          child: Text(
            word,
            key: Key('band-$band'),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 11.5, color: standsOut ? ink : inkSoft, fontWeight: standsOut ? FontWeight.w500 : FontWeight.w400),
          ),
        ),
      ]),
    );
    return faded ? Opacity(opacity: .62, child: row) : row;
  }
}

class _Track extends StatelessWidget {
  const _Track({required this.value, required this.range, required this.colour, this.glow = false});
  final double? value;
  final (double, double)? range;
  final Color colour;
  final bool glow;

  static const top = .5; // the track runs from 0 to 50%

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final w = box.maxWidth;
        double at(double v) => (v / top).clamp(0.0, 1.0) * w;
        return SizedBox(
          height: 18,
          child: Stack(clipBehavior: Clip.none, children: [
            Positioned(
              left: 0,
              right: 0,
              top: 4,
              height: 10,
              child: DecoratedBox(decoration: BoxDecoration(color: paper(.05), borderRadius: BorderRadius.circular(5))),
            ),
            if (range != null)
              Positioned(
                left: at(range!.$1),
                width: at(range!.$2) - at(range!.$1),
                top: 0,
                height: 18,
                child: DecoratedBox(
                  key: const Key('usual-box'),
                  decoration: BoxDecoration(
                    color: paper(.05),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: paper(.28)),
                  ),
                ),
              ),
            if (value != null)
              Positioned(
                left: 0,
                width: at(value!),
                top: 4,
                height: 10,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: colour,
                    borderRadius: BorderRadius.circular(5),
                    boxShadow: glow ? [BoxShadow(color: colour.withValues(alpha: .5), blurRadius: 10)] : null,
                  ),
                ),
              ),
          ]),
        );
      });
}

/// "Last 2 minutes": theta, alpha and beta lines (delta and gamma on a tap), gaps hatched.
class TwoMinuteCard extends StatefulWidget {
  const TwoMinuteCard({super.key, required this.state});
  final MonitorState state;

  @override
  State<TwoMinuteCard> createState() => _TwoMinuteCardState();
}

class _TwoMinuteCardState extends State<TwoMinuteCard> {
  final _shown = {'theta', 'alpha', 'beta'};

  @override
  Widget build(BuildContext context) {
    final s = widget.state;
    return MCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          const Expanded(child: Cap('Last 2 minutes')),
          for (final band in bands) ...[const SizedBox(width: 6), _chip(band)],
        ]),
        const SizedBox(height: 14),
        Expanded(
          child: CustomPaint(
            key: const Key('two-minutes'),
            size: Size.infinite,
            painter: TwoMinutePainter(seconds: s.seconds, shown: {..._shown}, usual: s.usual),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          s.usual?['alpha_share'] != null
              ? "Each line is one rhythm's share of the forehead signal. Shaded: your usual alpha. Hatched: no reading."
              : "Each line is one rhythm's share of the forehead signal. Hatched: no reading.",
          maxLines: 2,
          style: smallCaption,
        ),
      ]),
    );
  }

  Widget _chip(String band) {
    final on = _shown.contains(band);
    final colour = bandColours[band]!;
    return GestureDetector(
      onTap: () => setState(() => on ? _shown.remove(band) : _shown.add(band)),
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: Container(
          key: Key('chip-$band'),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: on ? paper(.06) : null,
            borderRadius: BorderRadius.circular(99),
            border: Border.all(color: on && band == 'alpha' ? alphaColour.withValues(alpha: .4) : hairline),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            GlyphMark(Glyph.dot, colour: colour, size: 8),
            const SizedBox(width: 6),
            Text(bandNames[band]!, style: TextStyle(fontSize: 11.5, color: on ? ink : caption)),
          ]),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------------------------
// Signals

class LiveSignals extends StatelessWidget {
  const LiveSignals({super.key, required this.state, required this.onMark});
  final MonitorState state;
  final Future<String?> Function(String label) onMark;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Expanded(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                PageHead(cap: liveCap(state), headline: state.headline),
                Expanded(flex: 184, child: ForeheadCard(state: state)),
                const SizedBox(height: 14),
                Expanded(flex: 262, child: RhythmLinesCard(state: state)),
              ]),
            ),
            const SizedBox(width: 24),
            // 380 wide at 1280, never under 320, so the cards' captions keep their words
            SizedBox(
              width: (MediaQuery.sizeOf(context).width * .3).clamp(320.0, 380.0),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                SizedBox(height: 200, child: HeartCard(state: state)),
                const SizedBox(height: 14),
                const BloodOxygenCard(),
                const SizedBox(height: 14),
                const Expanded(child: SeeingCard()),
              ]),
            ),
          ]),
        ),
        const SizedBox(height: 14),
        SizedBox(height: 136, child: SessionCard(state: state, onMark: onMark)),
      ]);
}

/// "Forehead signal · last 8 s": AF7 and AF8 raw, a quality tick per second, gaps hatched.
class ForeheadCard extends StatelessWidget {
  const ForeheadCard({super.key, required this.state});
  final MonitorState state;

  @override
  Widget build(BuildContext context) => MCard(
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          CardHead(
            'Forehead signal · last 8 s',
            trailing: Row(mainAxisSize: MainAxisSize.min, children: [
              note('µV · about 0.3 s behind'),
              const SizedBox(width: 8),
              const Tier('Well established', kind: TierKind.well),
            ]),
          ),
          const SizedBox(height: 6),
          Expanded(
            child: CustomPaint(
              key: const Key('forehead'),
              size: Size.infinite,
              painter: TracePainter(trace: state.eeg, channels: forehead, span: rawSpan, seconds: state.seconds, strip: true),
            ),
          ),
        ]),
      );
}

/// "Rhythms · last 2 min": theta, alpha and beta inside the usual range, with value and word.
class RhythmLinesCard extends StatelessWidget {
  const RhythmLinesCard({super.key, required this.state});
  final MonitorState state;

  @override
  Widget build(BuildContext context) => MCard(
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          CardHead(
            state.usual != null ? 'Rhythms · last 2 min · shaded = your usual range' : 'Rhythms · last 2 min',
            trailing: state.usual != null ? const Tier('Personal pattern') : note(state.progress.learning),
          ),
          for (final (i, band) in countedBands.indexed)
            Expanded(
              child: Container(
                decoration: i == 0 ? null : const BoxDecoration(border: Border(top: BorderSide(color: hairline))),
                child: Row(children: [
                  SizedBox(
                    width: 150,
                    child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(bandNames[band]!, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: band == 'alpha' ? alphaColour : ink)),
                      Text(bandHz[band]!, style: const TextStyle(fontSize: 11.5, color: caption)),
                    ]),
                  ),
                  Expanded(
                    child: SizedBox(
                      height: 46,
                      child: CustomPaint(
                        painter: SparkPainter(seconds: state.seconds, band: band, usual: state.usual?['${band}_share']),
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  SizedBox(
                    width: 110,
                    child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
                      Text(percent(state.recentShare(band)), style: const TextStyle(fontSize: 20, height: 1.2)),
                      Text(
                        bandWord(state, band),
                        maxLines: 1,
                        style: TextStyle(
                          fontSize: 11.5,
                          color: bandWord(state, band).startsWith('within') || state.usual == null ? inkSoft : alphaColour,
                        ),
                      ),
                    ]),
                  ),
                ]),
              ),
            ),
        ]),
      );
}

/// "Heart": the rate, the pulse trace, the beat-to-beat swing.
class HeartCard extends StatelessWidget {
  const HeartCard({super.key, required this.state});
  final MonitorState state;

  @override
  Widget build(BuildContext context) {
    final last = state.last;
    final bpm = last?.bpm;
    final rmssd = last?.rmssd;
    final heartWord = state.usual == null ? 'learning your usual' : usualPhrase(last?.words['hr_bpm'], within: 'within your usual');
    final swingWord = switch (last?.words['rmssd_ms']) {
      'above' => ' · higher than usual',
      'below' => ' · lower than usual',
      'within' => ' · within your usual',
      _ => '',
    };
    return MCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const CardHead('Heart · last 8 s', trailing: Tier('Well established', kind: TierKind.well)),
        const SizedBox(height: 4),
        Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
          Text(bpm == null ? '–' : '${bpm.round()}', key: const Key('bpm'), style: const TextStyle(fontSize: 44, letterSpacing: -1, height: 1.1)),
          const SizedBox(width: 8),
          const Text('bpm', style: TextStyle(color: inkSoft)),
          const Spacer(),
          Flexible(child: Text(heartWord, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: inkSoft))),
        ]),
        Expanded(child: CustomPaint(key: const Key('pulse'), size: Size.infinite, painter: PulsePainter(state.ppg))),
        Text(
          rmssd == null ? 'Beat-to-beat swing: no reading yet' : 'Beat-to-beat swing ${rmssd.round()} ms$swingWord',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: smallCaption,
        ),
      ]),
    );
  }
}

/// Blood oxygen stays off and collapsed in this stage (015 decision 12): no number.
class BloodOxygenCard extends StatelessWidget {
  const BloodOxygenCard({super.key});

  @override
  Widget build(BuildContext context) => const MCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          CardHead('Blood oxygen · forehead', trailing: Tier('Experimental', kind: TierKind.experimental)),
          SizedBox(height: 10),
          Text('Live blood oxygen comes in a later update.', style: muted),
        ]),
      );
}

/// "What you're seeing · alpha share": what the measure is, and what else moves it.
class SeeingCard extends StatelessWidget {
  const SeeingCard({super.key});

  @override
  Widget build(BuildContext context) => MCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Cap("What you're seeing · alpha share"),
          const SizedBox(height: 8),
          Expanded(
            child: SingleChildScrollView(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text.rich(
                  TextSpan(children: [
                    TextSpan(
                      text: 'The part of your forehead signal in the 8–13 Hz rhythm. It reliably grows when the eyes '
                          'close. Beyond that, what it means differs from person to person, so it is only ever '
                          'compared with ',
                    ),
                    TextSpan(text: 'your', style: TextStyle(fontStyle: FontStyle.italic)),
                    TextSpan(text: ' usual.'),
                  ]),
                  style: TextStyle(fontSize: 13, height: 1.55, color: inkBody),
                ),
                const SizedBox(height: 10),
                const Text.rich(
                  TextSpan(children: [
                    TextSpan(text: 'What else moves it: ', style: TextStyle(color: ink)),
                    TextSpan(text: 'closed or heavy eyes, drowsiness; jaw tension pushes it down.'),
                  ]),
                  style: TextStyle(fontSize: 12, height: 1.5, color: inkSoft),
                ),
                const SizedBox(height: 12),
                Wrap(spacing: 6, runSpacing: 6, children: const [
                  Tier('Well established · eyes closed', kind: TierKind.well),
                  Tier('Personal pattern · the rest'),
                ]),
              ]),
            ),
          ),
        ]),
      );
}

/// "This session": YOU, SIGNAL and EVENTS since the start, and the two mark buttons.
class SessionCard extends StatelessWidget {
  const SessionCard({super.key, required this.state, required this.onMark});
  final MonitorState state;
  final Future<String?> Function(String label) onMark;

  @override
  Widget build(BuildContext context) {
    final data = TimelineData.live(state);
    final minutes = ((data.end - data.start) / 60).floor();
    return MCard(
      padding: const EdgeInsets.fromLTRB(18, 10, 18, 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Cap('This session · $minutes min'),
          const SizedBox(width: 18),
          const Expanded(child: Align(alignment: Alignment.centerLeft, child: FittedBox(fit: BoxFit.scaleDown, child: TimelineLegend()))),
          const SizedBox(width: 12),
          MarkButtons(onMark: onMark),
        ]),
        const SizedBox(height: 6),
        Expanded(child: CustomPaint(key: const Key('session'), size: Size.infinite, painter: SessionPainter(data))),
      ]),
    );
  }
}

/// The key to a session timeline, its shapes drawn.
class TimelineLegend extends StatelessWidget {
  const TimelineLegend({super.key, this.usual = false});
  final bool usual; // Look back also says what the shading and hatching mean

  @override
  Widget build(BuildContext context) {
    const style = TextStyle(fontFamily: mono, fontSize: 10, color: caption);
    Widget item(Widget glyph, String text) =>
        Row(mainAxisSize: MainAxisSize.min, children: [glyph, const SizedBox(width: 5), Text(text, style: style)]);
    return Row(mainAxisSize: MainAxisSize.min, children: [
      if (usual) ...[
        const Text('shaded = your usual range · hatched = no reading', style: style),
        const SizedBox(width: 14),
      ] else ...[
        item(const GlyphMark(Glyph.dot, colour: ink, size: 7), 'your check-ins'),
        const SizedBox(width: 14),
        item(GlyphMark(Glyph.square, colour: scopeGreen.withValues(alpha: .6), size: 8), 'signal quality'),
        const SizedBox(width: 14),
      ],
      item(GlyphMark(Glyph.bar, colour: phosphorAmber.withValues(alpha: .7), size: 12), 'observation'),
      const SizedBox(width: 14),
      item(const GlyphMark(Glyph.diamond, colour: phosphorAmber, size: 8), 'mark'),
      const SizedBox(width: 14),
      item(const GlyphMark(Glyph.diamond, colour: phosphorAmber, size: 8, hollow: true), "doesn't match"),
    ]);
  }
}
