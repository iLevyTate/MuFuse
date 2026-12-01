// Fit (mockups/fit.png, fit.html; the head drawn from above as on Live): is each sensor touching
// and reading, what to do when it is not, a blink check, and how far the usual range has come.

import 'package:flutter/material.dart';

import 'live_clock.dart';
import 'monitor_charts.dart';
import 'monitor_head.dart';
import 'monitor_renders.dart';
import 'monitor_paint.dart';
import 'monitor_parts.dart';
import 'monitor_state.dart';
import 'theme.dart';

/// The word beside a sensor on Fit's head drawing; an ear sensor says "reading" in the seconds the
/// engine counts it (018).
String fitWord(String sensor, String? contact, [bool counted = false]) {
  if (isForehead(sensor)) {
    return switch (contact) {
      'good' => 'reading',
      'settling' => 'settling',
      'noisy' => 'noisy',
      'none' => 'not touching',
      _ => 'waiting',
    };
  }
  if (counted) return 'reading · behind the ear';
  return switch (contact) {
    'good' => 'not clean yet · behind the ear',
    'settling' || 'noisy' => 'on and off · behind the ear',
    'none' => 'not touching · behind the ear',
    _ => 'waiting',
  };
}

const _fixes = {
  'AF7': 'Move hair from under the left pad, then hold still',
  'AF8': 'Move hair from under the right pad, then hold still',
  'TP9': 'Lift hair behind your left ear',
  'TP10': 'Lift hair behind your right ear',
};

/// What to try when an ear sensor touches but does not read clean: a clenched jaw or a moving head.
const _earNotClean = 'Relax your jaw and hold still';

/// How long Fit waits before "Start anyway" (ux pass Fi3).
const anywayAfter = 120.0;

/// "1:23": seconds as minutes and seconds, rounded up.
String minSec(double seconds) {
  final s = seconds.ceil().clamp(0, 1 << 30);
  return '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
}

class FitPage extends StatelessWidget {
  const FitPage({super.key, required this.state, required this.onStart, this.onFit = 0});
  final MonitorState state;
  final VoidCallback onStart;
  final double onFit; // seconds on Fit so far, by the engine's clock

  @override
  Widget build(BuildContext context) {
    final pulse = state.last?.bpm != null;
    return Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Expanded(
        flex: 700,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          PageHead(cap: 'Getting a good reading', headline: state.fitHeadline),
          Expanded(
            child: MCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                CardHead('Where the sensors sit', trailing: note('shape · word · colour per sensor')),
                Expanded(
                  child: FitHead(
                    marks: SensorMark.all(state.contact, counts: state.counts, word: fitWord),
                    lit: pulse,
                  ),
                ),
              ]),
            ),
          ),
          const SizedBox(height: 14),
          SizedBox(height: 200, child: BlinkCard(state: state)),
        ]),
      ),
      const SizedBox(width: 24),
      Expanded(
        flex: 492,
        // the cards hug their content (ux pass Fi4); the column scrolls only on a short window
        child: SingleChildScrollView(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            SensorsCard(state: state),
            const SizedBox(height: 14),
            UsualCard(
              progress: state.progress,
              ready: state.fitted,
              onStart: onStart,
              onFit: onFit,
              cleanMinutes: state.cleanMinutes,
            ),
          ]),
        ),
      ),
    ]);
  }
}

/// "Confirm by doing · blink twice": the forehead signal of the last 5 s, and a dot ticked for
/// each blink the engine found on the forehead in the last 10 s (ux pass Fi2).
class BlinkCard extends StatelessWidget {
  const BlinkCard({super.key, required this.state});
  final MonitorState state;

  @override
  Widget build(BuildContext context) {
    final seen = state.blinksSeen.clamp(0, 2);
    final waiting = state.connected ? (state.eeg.isEmpty ? noSignalText : null) : noEngineText;
    return MCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          const Expanded(child: Cap('Confirm by doing · blink twice')),
          for (var i = 0; i < 2; i++) ...[_BlinkDot(seen: i < seen, key: Key('blink-dot-$i')), const SizedBox(width: 6)],
          const SizedBox(width: 4),
          Text('$seen of 2 seen', key: const Key('blinks-seen'), style: TextStyle(fontSize: 12, color: seen == 2 ? ink : caption)),
        ]),
        const SizedBox(height: 4),
        Expanded(
          child: waiting != null
              ? WaitLine(waiting)
              : CustomPaint(
                  key: const Key('blink'),
                  size: Size.infinite,
                  painter: TracePainter(trace: state.eeg, channels: forehead, span: 5, microvolts: 80, clock: LiveClockScope.of(context)),
                ),
        ),
        const SizedBox(height: 6),
        const Text(
          'Two spikes on both sides: the band is on the right way round and both forehead sensors pick you up.',
          maxLines: 2,
          style: TextStyle(fontSize: 12, color: inkSoft, height: 1.4),
        ),
      ]),
    );
  }
}

/// A blink still to see (an empty ring) or seen (a drawn tick in a filled ring).
class _BlinkDot extends StatelessWidget {
  const _BlinkDot({super.key, required this.seen});
  final bool seen;

  @override
  Widget build(BuildContext context) => Container(
        width: 18,
        height: 18,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: seen ? scopeGreen.withValues(alpha: .16) : null,
          border: Border.all(color: seen ? scopeGreen : paper(.25), width: 1.2),
        ),
        child: seen ? const Center(child: GlyphMark(Glyph.tick, colour: scopeGreen, size: 9)) : null,
      );
}

/// "Each sensor · touching / reading", and what to try when it won't settle; the card is as
/// tall as what it says (ux pass Fi4).
class SensorsCard extends StatelessWidget {
  const SensorsCard({super.key, required this.state});
  final MonitorState state;

  @override
  Widget build(BuildContext context) {
    final pulse = state.last?.bpm != null;
    return MCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Cap('Each sensor · touching / reading'),
        const SizedBox(height: 4),
        if (!state.connected) ...[const SizedBox(height: 6), const WaitLine(noEngineText, centre: false), const SizedBox(height: 6)],
        _sensor('AF7'),
        _sensor('AF8'),
        _row(
          first: false,
          glyph: GlyphMark(Glyph.square, colour: pulse ? scopeGreen : inkFaint, size: 10),
          name: 'Light',
          detail: Text(
            pulse ? '4 detectors · pulse visible' : '4 detectors · no pulse yet',
            style: const TextStyle(fontSize: 11.5, color: inkSoft),
          ),
          end: pulse ? const GlyphMark(Glyph.tick, colour: scopeGreen, size: 10) : const SizedBox.shrink(),
        ),
        _sensor('TP9'),
        _sensor('TP10'),
        const SizedBox(height: 6),
        Container(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
          decoration: BoxDecoration(color: paper(.035), borderRadius: BorderRadius.circular(12)),
          child: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Cap("If it won't settle"),
            SizedBox(height: 6),
            Text(
              'Wipe the forehead with a damp cloth (no alcohol) · tuck hair away · snug the band, not tight · '
              'dim bright light behind you · wait 30–60 s after each change',
              style: TextStyle(fontSize: 12, color: inkSoft, height: 1.5),
            ),
          ]),
        ),
      ]),
    );
  }

  Widget _sensor(String sensor) {
    final c = state.contact(sensor);
    final front = isForehead(sensor);
    final counted = state.counts(sensor);
    final touching = switch (c) {
      'good' => 'yes',
      'settling' || 'noisy' => front ? 'yes' : 'on and off',
      'none' => 'no',
      _ => counted ? 'yes' : '–',
    };
    // an ear sensor reads clean only in the seconds the engine counts it (018)
    final reading = !front && counted
        ? 'clean'
        : switch (c) {
            'good' => front ? 'clean' : 'not clean yet',
            'settling' => 'settling',
            'noisy' => 'noisy',
            'none' => 'none',
            _ => '–',
          };
    const bold = TextStyle(color: ink, fontWeight: FontWeight.w500);
    final detail = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text.rich(
        TextSpan(children: [
          const TextSpan(text: 'touching '),
          TextSpan(text: touching, style: bold),
          const TextSpan(text: ' · reading '),
          TextSpan(text: reading, style: bold),
        ]),
        style: const TextStyle(fontSize: 11.5, color: inkSoft),
      ),
      if (c != null && c != 'good' && (front || !counted)) Text(_fixes[sensor]!, style: const TextStyle(fontSize: 12, color: fairAmber)),
      if (!front && c == 'good' && !counted) const Text(_earNotClean, style: TextStyle(fontSize: 12, color: fairAmber)),
    ]);
    // a forehead sensor counts its clean seconds up to 10, then shows the tick (ux pass Fi1); an
    // ear sensor shows the tick in the seconds it is counted
    final streak = state.streak(sensor);
    final Widget end = front && c == 'good'
        ? (streak < 10
            ? Text('clean $streak s', key: Key('clean-$sensor'), style: const TextStyle(fontSize: 12, color: caption))
            : Row(key: Key('clean-$sensor'), mainAxisSize: MainAxisSize.min, children: const [
                Text('clean', style: TextStyle(fontSize: 12, color: caption)),
                SizedBox(width: 6),
                GlyphMark(Glyph.tick, colour: scopeGreen, size: 10),
              ]))
        : !front && counted
            ? Row(key: Key('clean-$sensor'), mainAxisSize: MainAxisSize.min, children: const [
                Text('reading', style: TextStyle(fontSize: 12, color: caption)),
                SizedBox(width: 6),
                GlyphMark(Glyph.tick, colour: scopeGreen, size: 10),
              ])
            : Text(
                switch (c) {
                  null => 'waiting',
                  'none' => 'not touching',
                  'good' => 'not clean yet',
                  _ => 'settling',
                },
                key: Key('end-$sensor'),
                style: const TextStyle(fontSize: 12, color: caption),
              );
    return _row(
      first: sensor == 'AF7',
      glyph: GlyphMark(Glyph.dot, colour: sensorColour(sensor, c, counted), dashed: !counted),
      name: sensor,
      detail: detail,
      end: end,
    );
  }

  Widget _row({required bool first, required Widget glyph, required String name, required Widget detail, required Widget end}) =>
      Container(
        key: Key('fit-$name'),
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: first ? null : const BoxDecoration(border: Border(top: BorderSide(color: hairline))),
        child: Row(children: [
          SizedBox(width: 20, child: Center(child: glyph)),
          const SizedBox(width: 8),
          SizedBox(width: 62, child: Text(name, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500))),
          Expanded(child: detail),
          const SizedBox(width: 10),
          end,
        ]),
      );
}

/// "Your usual": how far the usual range has come, and the way on to Live: "Start", amber, once
/// both forehead sensors read well for 10 s; before that "Start anyway", quiet, after 2 minutes.
class UsualCard extends StatelessWidget {
  const UsualCard({
    super.key,
    required this.progress,
    required this.ready,
    required this.onStart,
    this.onFit = 0,
    this.cleanMinutes = 0,
  });
  final Progress progress;
  final bool ready; // both forehead sensors have read well for 10 s
  final VoidCallback onStart;
  final double onFit; // seconds on Fit so far
  final int cleanMinutes; // this session's, towards the 10 it needs to count

  @override
  Widget build(BuildContext context) {
    final left = anywayAfter - onFit;
    return MCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Cap('Your usual'),
        const SizedBox(height: 8),
        Text(
          progress.ready ? 'Your usual range is ready' : progress.learning,
          key: const Key('usual-progress'),
          style: const TextStyle(fontSize: 15),
        ),
        const SizedBox(height: 10),
        SizedBox(height: 8, child: CustomPaint(size: Size.infinite, painter: _ProgressPainter(progress))),
        if (!progress.ready) ...[
          const SizedBox(height: 8),
          // what the half-filled segment is (ux pass Fi5)
          Text(
            cleanMinutes >= 10
                ? 'This session has its 10 clean minutes, so it counts.'
                : 'This session counts once it has 10 clean minutes ($cleanMinutes so far).',
            key: const Key('session-counts'),
            style: const TextStyle(fontSize: 12, color: ink, height: 1.45),
          ),
        ],
        const SizedBox(height: 8),
        Text(
          progress.ready
              ? 'Live compares each reading with it. It is built only from your own sessions, never from other people.'
              : 'Until then readings are shown without comparisons. Your usual comes only from your own sessions.',
          style: const TextStyle(fontSize: 12, color: inkSoft, height: 1.5),
        ),
        const SizedBox(height: 12),
        if (ready)
          Row(children: [MButton('Start', key: const Key('fit-start'), filled: true, onPressed: onStart)])
        else
          Row(children: [
            MButton('Start anyway', key: const Key('start-anyway'), ghost: true, onPressed: left <= 0 ? onStart : null),
            if (left > 0) ...[
              const SizedBox(width: 10),
              Text('in ${minSec(left)}', key: const Key('start-anyway-in'), style: const TextStyle(fontFamily: mono, fontSize: 12, color: caption)),
            ],
          ]),
        const SizedBox(height: 8),
        const Text(
          '“Start anyway” leaves blood oxygen off. Bad seconds are recorded and marked, never hidden.',
          style: TextStyle(fontSize: 11, color: caption, height: 1.4),
        ),
      ]),
    );
  }
}

class _ProgressPainter extends CustomPainter {
  _ProgressPainter(this.progress);
  final Progress progress;

  @override
  void paint(Canvas canvas, Size size) {
    final n = progress.needed;
    const gap = 6.0;
    final w = (size.width - gap * (n - 1)) / n;
    for (var i = 0; i < n; i++) {
      final done = i < progress.sessions;
      final now = !progress.ready && i == progress.sessions;
      final colour = done ? accent : (now ? accent.withValues(alpha: .4) : paper(.1));
      canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(i * (w + gap), 0, w, size.height), const Radius.circular(4)), fill(colour));
    }
  }

  @override
  bool shouldRepaint(_ProgressPainter old) => old.progress != progress;
}

const fitHeadNote = 'Dashed ring: not clean yet · turn the head to see each sensor';

/// Fit's head (020): the owner's renders, from above by default, turned with Front, Left, Back and
/// Right so each sensor can be seen where it sits; the live marks are drawn on top.
class FitHead extends StatefulWidget {
  const FitHead({super.key, required this.marks, required this.lit});
  final List<SensorMark> marks;
  final bool lit;

  @override
  State<FitHead> createState() => _FitHeadState();
}

class _FitHeadState extends State<FitHead> {
  HeadView _view = HeadView.top;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Expanded(
          child: HeadRender(view: _view, paintKey: const Key('head'), marks: widget.marks, lit: widget.lit, note: fitHeadNote),
        ),
        const SizedBox(height: 6),
        HeadViewSwitch(view: _view, onView: (v) => setState(() => _view = v)),
        const SizedBox(height: 6),
        const Text(fitHeadNote, textAlign: TextAlign.center, style: smallCaption),
      ]);
}
