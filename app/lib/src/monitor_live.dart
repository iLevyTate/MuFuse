// Live (015 decisions 14-18): Overview (mockups/live-overview.png, overview2.html) and Signals
// (mockups/live-signals.png, live3.html). Words describe the signal against the person's usual
// range, never the person. The ears (018) are measures of their own, shown beside the forehead's in
// the seconds they read clean.

import 'package:material_ui/material_ui.dart';

import 'live_clock.dart';

import 'monitor_charts.dart';
import 'monitor_head.dart';
import 'monitor_renders.dart';
import 'monitor_paint.dart';
import 'monitor_parts.dart';
import 'monitor_state.dart';
import 'notes.dart';
import 'theme.dart';

const bandHz = {'delta': '2–4 Hz', 'theta': '4–8 Hz', 'alpha': '8–13 Hz', 'beta': '13–30 Hz', 'gamma': '30–40 Hz'};
const faintBandWords = {'delta': 'mostly eye movement here', 'gamma': 'mostly muscle here'};

/// What the bars are (039): each rhythm's share of the 2–40 Hz forehead signal. Alpha's word is not
/// its share's: it is alpha above the background slope against your usual, the compared alpha.
const sharesOf = 'share of 2–40 Hz';

/// What the rhythm lines need before they are worth drawing (ux pass G5).
const fewSecondsText = 'Lines appear after a few seconds of reading.';

String liveCap(MonitorState s) => 'Live · ${(s.elapsed / 60).floor()} min';

/// The word for a counted rhythm's share of the last 10 s against the usual range: the
/// forehead's, or with `ears` the ears' against their own usual.
String bandWord(MonitorState s, String band, {bool ears = false}) {
  final faint = faintBandWords[band];
  if (faint != null) return faint;
  if (band == 'alpha' && !ears) {
    // 039: the forehead's alpha is compared as alpha above the background slope, not as a share
    final range = s.usual?['alpha_above'];
    if (range == null) return 'learning your usual';
    final w = usualPhrase(usualWord(s.recentValue('alpha_above'), range));
    return w.isEmpty ? '' : 'over background: $w';
  }
  final range = s.usual?['${ears ? 'ears_' : ''}${band}_share'];
  if (range == null) return 'learning your usual';
  return usualPhrase(usualWord(ears ? s.recentEars(band) : s.recentShare(band), range));
}

/// The one faint line while no ear sensor reads clean.
const earsNotCleanText = 'Ears not reading clean right now.';

/// "Forehead | Behind the ears": which sensors a rhythms card shows; the forehead by default.
class SensorsSwitch extends StatelessWidget {
  const SensorsSwitch({super.key, required this.ears, required this.onChanged});
  final bool ears;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => Segments<bool>(
        values: const [false, true],
        label: (e) => e ? 'Behind the ears' : 'Forehead',
        selected: ears,
        onSelect: onChanged,
        small: true,
      );
}

/// Decision 17's words for a value against its usual range: "above your usual range".
String rangePhrase(String? word) => switch (word) {
      'above' => 'above your usual range',
      'below' => 'below your usual range',
      'within' => 'within your usual range',
      _ => '',
    };

/// The seconds with a share, enough for lines once there are a few.
bool _fewSeconds(MonitorState s) => s.seconds.where((x) => x.shares['alpha'] != null).length < 3;

// ---------------------------------------------------------------------------------------------
// Overview

class LiveOverview extends StatelessWidget {
  const LiveOverview({super.key, required this.state, required this.onMark, this.onWrite});
  final MonitorState state;
  final Future<String?> Function(String label) onMark;
  final VoidCallback? onWrite; // opens the note box (019)

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        PageHead(cap: liveCap(state), headline: state.headline, trailing: MarkButtons(onMark: onMark, onWrite: onWrite, ready: state.connected && state.seconds.isNotEmpty), trailingTop: onWrite == null ? 40 : 4),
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

/// "Where it comes from": the head from above and a row per sensor with its raw trace; or, with
/// Map, the brain map (022): one rhythm's share at each sensor point against your usual.
class SourceCard extends StatefulWidget {
  const SourceCard({super.key, required this.state});
  final MonitorState state;

  @override
  State<SourceCard> createState() => _SourceCardState();
}

const mapNote = "Colour between the 4 sensors is estimated from them. Each sensor's own reading is written beside it.";

/// Each sensor's share of `band` over the last 10 s and its word against your usual: the forehead
/// against the forehead's usual, an ear against the ears' (018). No number without clean seconds.
Map<String, ActivityMark> activityOf(MonitorState state, String band) {
  final recent = [for (final s in state.seconds) if (state.seconds.isNotEmpty && s.t > state.seconds.last.t - 10) s];
  final usual = state.usual;
  return {
    for (final sensor in const ['AF7', 'AF8', 'TP9', 'TP10'])
      sensor: () {
        final values = [for (final s in recent) ?s.perSensor[sensor]?[band]];
        if (values.isEmpty) {
          return ActivityMark(why: isForehead(sensor) ? 'no clean reading' : 'not clean');
        }
        final share = values.reduce((a, b) => a + b) / values.length;
        final range = usual?[isForehead(sensor) ? '${band}_share' : 'ears_${band}_share'];
        return ActivityMark(share: share, word: usualWord(share, range), score: usualScore(share, range));
      }(),
  };
}

class _SourceCardState extends State<SourceCard> {
  bool _map = false;
  String _band = 'alpha';

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final pulse = state.last?.bpm != null;
    final waiting = state.connected ? (state.eeg.isEmpty ? noSignalText : null) : noEngineText;
    final clock = LiveClockScope.of(context);
    return MCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        CardHead(
          'Where it comes from',
          trailing: Segments<bool>(
            key: const Key('map-switch'),
            values: const [false, true],
            label: (m) => m ? 'Map' : 'Contact',
            selected: _map,
            onSelect: (m) => setState(() => _map = m),
            small: true,
          ),
        ),
        Expanded(
          // the owner's render from above, each sensor's live mark drawn where it sits (020)
          child: HeadRender(
            view: HeadView.top,
            paintKey: const Key('head'),
            marks: SensorMark.all(state.contact, counts: state.counts),
            lit: pulse,
            note: _map ? mapNote : headNote,
            activity: _map ? activityOf(state, _band) : null,
            activityColour: bandColours[_band]!,
            band: _band,
          ),
        ),
        if (_map) ...[
          Center(
            child: Segments<String>(
              key: const Key('map-band'),
              values: const ['theta', 'alpha', 'beta'],
              label: (b) => '${b[0].toUpperCase()}${b.substring(1)}',
              selected: _band,
              onSelect: (b) => setState(() => _band = b),
              small: true,
            ),
          ),
          const SizedBox(height: 6),
          const Center(child: MapLegend(key: Key('map-legend'))),
          const SizedBox(height: 4),
        ],
        Text(_map ? mapNote : headNote, key: const Key('head-note'), textAlign: TextAlign.center, style: smallCaption),
        if (waiting != null) ...[const SizedBox(height: 4), WaitLine(waiting)],
        const SizedBox(height: 6),
        for (final (sensor, place) in const [
          ('AF7', 'left forehead'),
          ('AF8', 'right forehead'),
          ('TP9', 'behind left ear'),
          ('TP10', 'behind right ear'),
        ])
          _row(
            glyph: SignalBars(
              signalBars(sensor, state.contact(sensor), state.counts(sensor)),
              key: Key('bars-$sensor'),
              colour: sensorColour(sensor, state.contact(sensor), state.counts(sensor)),
            ),
            name: sensor,
            place: place,
            trace: MiniTracePainter(state.eeg, sensor, dim: !state.counts(sensor), clock: clock),
            status: Text(
              sensorWord(sensor, state.contact(sensor), state.counts(sensor)),
              key: Key('word-$sensor'),
              textAlign: TextAlign.right,
              maxLines: 1,
              style: TextStyle(fontSize: 11.5, color: sensorColour(sensor, state.contact(sensor), state.counts(sensor))),
            ),
          ),
        // the light row shows the pulse; "Experimental" belongs to blood oxygen only (ux pass O3)
        _row(
          glyph: GlyphMark(Glyph.square, colour: pulse ? scopeGreen : inkFaint, hollow: true),
          name: 'Light',
          place: 'pulse',
          trace: MiniTracePainter(state.ppg, 'ppg', span: 3, normalise: true, invert: true, width: 1.1, clock: clock),
          status: Text(
            pulse ? 'reading' : 'no pulse',
            key: const Key('word-light'),
            maxLines: 1,
            style: TextStyle(fontSize: 11.5, color: pulse ? scopeGreen : caption),
          ),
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

/// The caption under the head on Live.
const headNote = 'Seen from above · bars show how well each sensor reads';

/// "Brain rhythms · last 10 s": the forehead's five bars, delta and gamma faded; or, behind the
/// ears, their theta, alpha and beta against their own usual (018).
class RhythmsNowCard extends StatefulWidget {
  const RhythmsNowCard({super.key, required this.state});
  final MonitorState state;

  @override
  State<RhythmsNowCard> createState() => _RhythmsNowCardState();
}

class _RhythmsNowCardState extends State<RhythmsNowCard> {
  bool _ears = false;

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final waiting = waitingText(state);
    final cleanEars = state.earSeconds();
    return MCard(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          const Cap('Brain rhythms · last 10 s'),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              '$sharesOf · ${state.usual != null ? 'shaded = your usual' : state.progress.learning}',
              key: const Key('shares-of'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: minSans, color: caption),
            ),
          ),
          const SizedBox(width: 10),
          SensorsSwitch(key: const Key('rhythms-sensors'), ears: _ears, onChanged: (e) => setState(() => _ears = e)),
        ]),
        const SizedBox(height: 4),
        if (waiting != null)
          Expanded(child: WaitLine(waiting))
        else if (_ears && cleanEars == 0)
          const Expanded(child: WaitLine(earsNotCleanText))
        else if (_ears) ...[
          for (final band in countedBands) _BandRow(state: state, band: band, ears: true),
          const Spacer(),
          Text(
            '${earsCoverageText(state.earsCoverage)}. The ears have a usual range of their own.',
            key: const Key('ears-caption'),
            maxLines: 2,
            style: smallCaption,
          ),
        ] else
          for (final band in bands) _BandRow(state: state, band: band),
      ]),
    );
  }
}

class _BandRow extends StatelessWidget {
  const _BandRow({required this.state, required this.band, this.ears = false});
  final MonitorState state;
  final String band;
  final bool ears; // the ears' share against their own usual

  @override
  Widget build(BuildContext context) {
    final faded = faintBandWords.containsKey(band);
    final value = ears ? state.recentEars(band) : state.recentShare(band);
    final range = faded ? null : state.usual?['${ears ? 'ears_' : ''}${band}_share'];
    final colour = bandColours[band]!;
    final word = bandWord(state, band, ears: ears);
    final standsOut = word == 'above usual' || word == 'below usual';
    final row = SizedBox(
      height: 34,
      child: Row(children: [
        SizedBox(
          width: 118,
          child: Text.rich(TextSpan(children: [
            TextSpan(text: bandNames[band], style: const TextStyle(fontSize: 13.5)),
            TextSpan(text: '  ${bandHz[band]}', style: const TextStyle(fontFamily: mono, fontSize: minMono, color: caption)),
          ]), maxLines: 1),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Glides(
            value: value,
            builder: (v) => UsualTrack(value: v, range: range, colour: colour, glow: band == 'alpha'),
          ),
        ),
        const SizedBox(width: 10),
        SizedBox(
          width: 44,
          child: Glides(
            value: value,
            builder: (v) => Text(percent(v), textAlign: TextAlign.right, style: TextStyle(fontFamily: mono, fontSize: 13, color: colour)),
          ),
        ),
        const SizedBox(width: 10),
        SizedBox(
          width: 160,
          child: Text(
            word,
            key: Key(ears ? 'ears-band-$band' : 'band-$band'),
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

/// A share's bar (ux pass O1): the usual range a soft shaded band behind the track with a thin
/// bracket under it, and the fill on top, so where the fill ends always shows.
class UsualTrack extends StatelessWidget {
  const UsualTrack({super.key, required this.value, required this.range, required this.colour, this.glow = false});
  final double? value;
  final (double, double)? range;
  final Color colour;
  final bool glow;

  static const top = .5; // the track runs from 0 to 50%

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final w = box.maxWidth;
        double at(double v) => (v / top).clamp(0.0, 1.0) * w;
        final r = range;
        return SizedBox(
          height: 22,
          child: Stack(clipBehavior: Clip.none, children: [
            if (r != null)
              Positioned(
                left: at(r.$1),
                width: at(r.$2) - at(r.$1),
                top: 0,
                height: 18,
                child: DecoratedBox(
                  key: const Key('usual-band'),
                  decoration: BoxDecoration(color: paper(.11), borderRadius: BorderRadius.circular(4)),
                ),
              ),
            Positioned(
              left: 0,
              right: 0,
              top: 4,
              height: 10,
              child: DecoratedBox(decoration: BoxDecoration(color: paper(.05), borderRadius: BorderRadius.circular(5))),
            ),
            if (value != null)
              Positioned(
                left: 0,
                width: at(value!),
                top: 4,
                height: 10,
                child: DecoratedBox(
                  key: const Key('share-fill'),
                  decoration: BoxDecoration(
                    color: colour,
                    borderRadius: BorderRadius.circular(5),
                    boxShadow: glow ? [BoxShadow(color: colour.withValues(alpha: .5), blurRadius: 10)] : null,
                  ),
                ),
              ),
            if (r != null)
              Positioned(
                left: at(r.$1),
                width: at(r.$2) - at(r.$1),
                top: 18,
                height: 4,
                child: const CustomPaint(key: Key('usual-bracket'), painter: _Bracket()),
              ),
          ]),
        );
      });
}

/// A thin bracket under the usual range: a line with its ends turned up.
class _Bracket extends CustomPainter {
  const _Bracket();

  @override
  void paint(Canvas canvas, Size size) {
    final p = stroke(paper(.4), 1, round: false);
    final y = size.height - .5;
    canvas.drawLine(Offset(.5, 0), Offset(.5, y), p);
    canvas.drawLine(Offset(.5, y), Offset(size.width - .5, y), p);
    canvas.drawLine(Offset(size.width - .5, 0), Offset(size.width - .5, y), p);
  }

  @override
  bool shouldRepaint(_Bracket old) => false;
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
    final waiting = waitingText(s) ?? (_fewSeconds(s) ? fewSecondsText : null);
    return MCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          const Expanded(child: Cap('Last 2 minutes')),
          for (final band in bands) ...[const SizedBox(width: 6), _chip(band)],
        ]),
        const SizedBox(height: 14),
        Expanded(
          child: waiting != null
              ? WaitLine(waiting)
              : CustomPaint(
                  key: const Key('two-minutes'),
                  size: Size.infinite,
                  painter: TwoMinutePainter(seconds: s.seconds, shown: {..._shown}, usual: s.usual, clock: LiveClockScope.of(context)),
                ),
        ),
        const SizedBox(height: 8),
        Text(
          s.usual?['alpha_share'] != null
              ? "Each line is one rhythm's share of the 2–40 Hz forehead signal. Shaded: your usual alpha. Hatched: no reading."
              : "Each line is one rhythm's share of the 2–40 Hz forehead signal. Hatched: no reading.",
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

class LiveSignals extends StatefulWidget {
  const LiveSignals({super.key, required this.state, required this.onMark, this.onLearn, this.onWrite});
  final MonitorState state;
  final Future<String?> Function(String label) onMark;
  final VoidCallback? onWrite; // opens the note box (019)
  final ValueChanged<String>? onLearn; // opens a note in Learn

  @override
  State<LiveSignals> createState() => _LiveSignalsState();
}

class _LiveSignalsState extends State<LiveSignals> {
  bool _ears = false; // the rhythm lines show the ears: "What you're seeing" explains them (ux 030)

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final onMark = widget.onMark;
    final onWrite = widget.onWrite;
    final onLearn = widget.onLearn;
    final seeing = _ears ? noteById(state.notes, 'ear-sensors') ?? seeingNote(state.notes, state.observations) : seeingNote(state.notes, state.observations);
    final short = MediaQuery.sizeOf(context).height < 800;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        // the marks sit at the header's right, as on Overview (ux pass G2)
        PageHead(cap: liveCap(state), headline: state.headline, trailing: MarkButtons(onMark: onMark, onWrite: onWrite, ready: state.connected && state.seconds.isNotEmpty), trailingTop: onWrite == null ? 40 : 4),
        Expanded(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Expanded(flex: 184, child: ForeheadCard(state: state)),
                const SizedBox(height: 14),
                Expanded(flex: 262, child: RhythmLinesCard(state: state, onEars: (e) => setState(() => _ears = e))),
              ]),
            ),
            const SizedBox(width: 24),
            // 380 wide at 1280, never under 320, so the cards' captions keep their words
            SizedBox(
              width: (MediaQuery.sizeOf(context).width * .3).clamp(320.0, 380.0),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                // a little tighter on short windows, so blood oxygen and "What you're seeing" fit
                SizedBox(height: short ? 150 : 176, child: HeartCard(state: state)),
                SizedBox(height: short ? 10 : 12),
                BloodOxygenCard(state: state, traceHeight: short ? 32 : 40),
                SizedBox(height: short ? 10 : 12),
                Expanded(
                  child: SeeingCard(note: seeing, connected: state.connected, onLearn: onLearn),
                ),
              ]),
            ),
          ]),
        ),
        const SizedBox(height: 14),
        SizedBox(height: 112, child: SessionCard(state: state)),
      ]);
  }
}

/// "Forehead signal · last 8 s": AF7 and AF8 raw, a quality tick per second, gaps hatched.
class ForeheadCard extends StatelessWidget {
  const ForeheadCard({super.key, required this.state});
  final MonitorState state;

  @override
  Widget build(BuildContext context) {
    final waiting = state.connected ? (state.eeg.isEmpty ? noSignalText : null) : noEngineText;
    return MCard(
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
          child: waiting != null
              ? WaitLine(waiting)
              : CustomPaint(
                  key: const Key('forehead'),
                  size: Size.infinite,
                  painter: TracePainter(trace: state.eeg, channels: forehead, span: rawSpan, seconds: state.seconds, strip: true, clock: LiveClockScope.of(context)),
                ),
        ),
      ]),
    );
  }
}

/// "Rhythms · last 2 min": theta, alpha and beta inside the usual range, with value and word; the
/// forehead's, or the ears' in the seconds they read clean (018).
class RhythmLinesCard extends StatefulWidget {
  const RhythmLinesCard({super.key, required this.state, this.onEars});
  final MonitorState state;
  final ValueChanged<bool>? onEars; // told when the ears are chosen or left

  @override
  State<RhythmLinesCard> createState() => _RhythmLinesCardState();
}

class _RhythmLinesCardState extends State<RhythmLinesCard> {
  bool _ears = false;

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final ears = _ears;
    final noEars = ears && !state.seconds.any((s) => s.ears?['alpha'] != null);
    final waiting = waitingText(state) ?? (_fewSeconds(state) ? fewSecondsText : (noEars ? earsNotCleanText : null));
    final prefix = ears ? 'ears_' : '';
    return MCard(
      padding: const EdgeInsets.fromLTRB(18, 10, 18, 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          const Expanded(child: Cap('Rhythms · last 2 min')),
          const SizedBox(width: 8),
          SensorsSwitch(key: const Key('lines-sensors'), ears: ears, onChanged: (e) {
            setState(() => _ears = e);
            widget.onEars?.call(e);
          }),
          const SizedBox(width: 8),
          state.usual != null ? const Tier('Personal pattern') : note(state.progress.learning),
        ]),
        if (waiting != null)
          Expanded(child: WaitLine(waiting))
        else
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
                      height: 48,
                      child: CustomPaint(
                        painter: SparkPainter(
                          seconds: state.seconds,
                          band: band,
                          usual: state.usual?['$prefix${band}_share'],
                          value: ears ? (s) => (s.ears ?? const {})[band] : null,
                          clock: LiveClockScope.of(context),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  SizedBox(
                    width: 110,
                    child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
                      Text(percent(ears ? state.recentEars(band) : state.recentShare(band)), style: const TextStyle(fontSize: 20, height: 1.2)),
                      Text(
                        bandWord(state, band, ears: ears),
                        maxLines: 1,
                        style: TextStyle(
                          fontSize: 11.5,
                          color: bandWord(state, band, ears: ears).startsWith('within') || state.usual == null ? inkSoft : alphaColour,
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
}

/// What the beat-to-beat swing needs said beside it (039, `beat-to-beat` note).
const swingCaveat = 'reads high from the forehead light; not compared';

/// "Heart": the rate, the pulse trace, the beat-to-beat swing (Experimental, its note's tier; 039:
/// it reads about 2.3 times an ECG's value, so it says so and is compared with nothing).
class HeartCard extends StatelessWidget {
  const HeartCard({super.key, required this.state});
  final MonitorState state;

  @override
  Widget build(BuildContext context) {
    final last = state.last;
    final bpm = last?.bpm;
    final rmssd = last?.rmssd;
    final waiting = state.connected ? (state.ppg.isEmpty ? 'Waiting for a pulse in the light on the forehead.' : null) : noEngineText;
    final heartWord = bpm == null
        ? 'not enough beats yet'
        : (state.usual == null ? 'learning your usual' : rangePhrase(last?.words['hr_bpm']));
    return MCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const CardHead('Heart · last 8 s', trailing: Tier('Well established', kind: TierKind.well)),
        if (waiting != null)
          Expanded(child: WaitLine(waiting))
        else ...[
          const SizedBox(height: 2),
          Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
            Text(bpm == null ? '–' : '${bpm.round()}', key: const Key('bpm'), style: const TextStyle(fontSize: 40, letterSpacing: -1, height: 1.1)),
            const SizedBox(width: 8),
            const Text('bpm', style: TextStyle(color: inkSoft)),
            const SizedBox(width: 12),
            Expanded(
              child: Text(heartWord, key: const Key('heart-word'), maxLines: 1, textAlign: TextAlign.right, style: const TextStyle(fontSize: 12.5, color: inkSoft)),
            ),
          ]),
          Expanded(child: CustomPaint(key: const Key('pulse'), size: Size.infinite, painter: PulsePainter(state.ppg, clock: LiveClockScope.of(context)))),
          Row(children: [
            Expanded(
              child: Text(
                rmssd == null ? 'Beat-to-beat swing: no reading yet' : 'Beat-to-beat swing ${rmssd.round()} ms\n$swingCaveat',
                key: const Key('swing'),
                maxLines: 2,
                style: smallCaption,
              ),
            ),
            const SizedBox(width: 8),
            const Tier('Experimental', key: Key('swing-tier'), kind: TierKind.experimental),
          ]),
        ],
      ]),
    );
  }
}

/// Blood oxygen, live (015 decision 12, 016 stage d2): Experimental, relative units, the far
/// detectors beside the near ones, and how far to trust it said next to it.
class BloodOxygenCard extends StatelessWidget {
  const BloodOxygenCard({super.key, required this.state, this.traceHeight = 40});
  final MonitorState state;
  final double traceHeight;

  static const caveat = "Changes, not levels. On research data it rose at a task's start no more "
      'often than chance.';

  @override
  Widget build(BuildContext context) {
    final now = state.seconds.isEmpty ? const Oxygen() : state.seconds.last.oxygen;
    final Widget body = switch (now.state) {
      'reading' => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SizedBox(
            height: traceHeight,
            child: CustomPaint(key: const Key('oxygen-trace'), size: Size.infinite, painter: OxygenPainter(state.seconds, clock: LiveClockScope.of(context))),
          ),
          const SizedBox(height: 4),
          const Text(caveat, key: Key('oxygen-caveat'), style: smallCaption),
        ]),
      'settling' => Text(
          'Gathering 30 s of light for its baseline'
          '${now.settleLeft == null ? '' : ' · ${now.settleLeft!.ceil()} s left'}.',
          key: const Key('oxygen-settling'),
          style: muted,
        ),
      // "off" only when seconds come in without light; before any reading, it waits like the rest
      _ => Text(
          state.seconds.isEmpty ? 'Waiting for a reading.' : 'Off: the headband is not sending its light channels.',
          key: const Key('oxygen-off'),
          style: muted,
        ),
    };
    return MCard(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        const Row(children: [
          Expanded(child: Cap('Blood oxygen · relative')),
          SizedBox(width: 8),
          Tier('Experimental', kind: TierKind.experimental),
        ]),
        const SizedBox(height: 6),
        body,
      ]),
    );
  }
}

/// "What you're seeing": the note for the measure that moved most recently, else alpha share's,
/// as the knowledge base has it (015 decision 21): its first two sentences, never cut off, and the
/// way to the whole note in Learn (ux pass S1).
class SeeingCard extends StatelessWidget {
  const SeeingCard({super.key, required this.note, this.connected = true, this.onLearn});
  final Note? note;
  final bool connected;
  final ValueChanged<String>? onLearn;

  static const style = TextStyle(fontSize: 13, height: 1.55, color: inkBody);

  @override
  Widget build(BuildContext context) {
    final n = note;
    return MCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Cap("What you're seeing${n == null ? '' : ' · ${n.title}'}"),
        const SizedBox(height: 8),
        Expanded(
          child: n == null
              ? WaitLine(connected ? 'Reading the notes…' : noEngineText, centre: false)
              : LayoutBuilder(builder: (context, box) {
                  final full = DefaultTextStyle.of(context).style.merge(style);
                  final text = _fitting(n, full, MediaQuery.textScalerOf(context), box.maxWidth, box.maxHeight - 36);
                  return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(text, key: const Key('seeing-text'), style: style),
                    const SizedBox(height: 6),
                    Row(children: [
                      LinkText('Read more in Learn ›', key: const Key('read-more'), onTap: () => onLearn?.call(n.id)),
                      const Spacer(),
                      Tier(n.tier, kind: tierKind(n.tier)),
                    ]),
                  ]);
                }),
        ),
      ]),
    );
  }

  /// The first two sentences of the note when they fit in `height`, else the first one.
  static String _fitting(Note n, TextStyle style, TextScaler scaler, double width, double height) {
    final all = sentences(n.paragraphs.isEmpty ? '' : n.paragraphs.first);
    if (all.isEmpty) return '';
    final two = all.take(2).join(' ');
    final tp = TextPainter(text: TextSpan(text: two, style: style), textDirection: TextDirection.ltr, textScaler: scaler)
      ..layout(maxWidth: width);
    return tp.height <= height ? two : all.first;
  }
}

/// "This session": YOU, SIGNAL and EVENTS since the start; the marks sit in the page's header.
class SessionCard extends StatelessWidget {
  const SessionCard({super.key, required this.state});
  final MonitorState state;

  @override
  Widget build(BuildContext context) {
    final data = TimelineData.live(state);
    final minutes = ((data.end - data.start) / 60).floor();
    final waiting = state.connected ? (state.seconds.isEmpty && state.current == null ? noSignalText : null) : noEngineText;
    final painter = SessionPainter(data);
    return MCard(
      padding: const EdgeInsets.fromLTRB(18, 10, 18, 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Cap(waiting == null ? 'This session · $minutes min' : 'This session'),
          const SizedBox(width: 18),
          const Expanded(child: Align(alignment: Alignment.centerLeft, child: FittedBox(fit: BoxFit.scaleDown, child: TimelineLegend()))),
        ]),
        const SizedBox(height: 6),
        Expanded(
          child: waiting != null
              ? WaitLine(waiting)
              : TimelineView(key: const Key('session'), painter: painter, hovers: painter.hovers),
        ),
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
    const style = TextStyle(fontFamily: mono, fontSize: minMono, color: caption);
    Widget item(Widget glyph, String text) =>
        Row(mainAxisSize: MainAxisSize.min, children: [glyph, const SizedBox(width: 5), Text(text, style: style)]);
    return Row(mainAxisSize: MainAxisSize.min, children: [
      if (usual) ...[
        const Text('shaded = your usual · hatched = no reading', style: style),
        const SizedBox(width: 14),
      ] else ...[
        item(const GlyphMark(Glyph.dot, colour: ink, size: 7), 'your check-ins'),
        const SizedBox(width: 14),
        item(GlyphMark(Glyph.square, colour: scopeGreen.withValues(alpha: .6), size: 8), 'signal quality'),
        const SizedBox(width: 14),
      ],
      item(GlyphMark(Glyph.bar, colour: accent.withValues(alpha: .7), size: 12), 'observation'),
      const SizedBox(width: 14),
      item(const GlyphMark(Glyph.diamond, colour: accent, size: 8), 'mark'),
      const SizedBox(width: 14),
      item(const GlyphMark(Glyph.diamond, colour: accent, size: 8, hollow: true), "doesn't match"),
    ]);
  }
}
