// Fit (mockups/fit.png, fit.html; the head drawn from above as on Live): is each sensor touching
// and reading, what to do when it is not, a blink check, and how far the usual range has come.

import 'package:flutter/material.dart';

import 'monitor_charts.dart';
import 'monitor_head.dart';
import 'monitor_paint.dart';
import 'monitor_parts.dart';
import 'monitor_state.dart';
import 'theme.dart';

/// The word beside a sensor on Fit's head drawing.
String fitWord(String sensor, String? contact) {
  if (isCounted(sensor)) {
    return switch (contact) {
      'good' => 'reading',
      'settling' => 'settling',
      'noisy' => 'noisy',
      'none' => 'not touching',
      _ => 'waiting',
    };
  }
  return switch (contact) {
    'good' => 'touching · behind the ear',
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

class FitPage extends StatelessWidget {
  const FitPage({super.key, required this.state, required this.onStart, this.showContinue = false});
  final MonitorState state;
  final VoidCallback onStart;
  final bool showContinue; // after 2 minutes on Fit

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
                CardHead('Where the sensors sit · from above', trailing: note('shape · word · colour per sensor')),
                Expanded(
                  child: CustomPaint(
                    key: const Key('head'),
                    size: Size.infinite,
                    painter: HeadPainter(
                      sensors: SensorMark.all(state.contact, word: fitWord),
                      labels: HeadLabels.leaders,
                      lit: pulse,
                      note: 'nose at the top · ◆ light · ▢ light detectors (blood oxygen)',
                    ),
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
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Expanded(child: SensorsCard(state: state)),
          const SizedBox(height: 14),
          UsualCard(progress: state.progress, ready: state.fitted, onStart: onStart, showContinue: showContinue),
        ]),
      ),
    ]);
  }
}

/// "Confirm by doing · blink twice": the forehead signal of the last 5 s.
class BlinkCard extends StatelessWidget {
  const BlinkCard({super.key, required this.state});
  final MonitorState state;

  @override
  Widget build(BuildContext context) => MCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Cap('Confirm by doing · blink twice'),
          const SizedBox(height: 4),
          Expanded(
            child: CustomPaint(
              key: const Key('blink'),
              size: Size.infinite,
              painter: TracePainter(trace: state.eeg, channels: forehead, span: 5, microvolts: 80),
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

/// "Each sensor · touching / reading", and what to try when it won't settle.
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
        Expanded(
          child: SingleChildScrollView(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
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
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                decoration: BoxDecoration(color: paper(.035), borderRadius: BorderRadius.circular(12)),
                child: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Cap("If it won't settle"),
                  SizedBox(height: 6),
                  Text(
                    'Wipe the forehead with a damp cloth (no alcohol) · tuck hair away · snug the band, not tight · '
                    'dim bright light behind you · wait 30–60 s after each change',
                    style: TextStyle(fontSize: 12, color: inkSoft, height: 1.6),
                  ),
                ]),
              ),
            ]),
          ),
        ),
      ]),
    );
  }

  Widget _sensor(String sensor) {
    final c = state.contact(sensor);
    final counted = isCounted(sensor);
    final touching = switch (c) {
      'good' => 'yes',
      'settling' || 'noisy' => counted ? 'yes' : 'on and off',
      'none' => 'no',
      _ => '–',
    };
    final reading = switch (c) {
      'good' => 'clean',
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
          if (counted) ...[const TextSpan(text: ' · reading '), TextSpan(text: reading, style: bold)],
          if (!counted && c == 'good') const TextSpan(text: ' · shown raw, not counted yet'),
        ]),
        style: const TextStyle(fontSize: 11.5, color: inkSoft),
      ),
      if (c != null && c != 'good') Text(_fixes[sensor]!, style: const TextStyle(fontSize: 12, color: fairAmber)),
    ]);
    final streak = state.streak(sensor);
    final Widget end = c == 'good'
        ? Row(mainAxisSize: MainAxisSize.min, children: [
            if (counted) Text('$streak s', style: const TextStyle(fontSize: 12, color: caption)),
            const SizedBox(width: 4),
            const GlyphMark(Glyph.tick, colour: scopeGreen, size: 10),
          ])
        : Text(c == null ? 'waiting' : (c == 'none' ? 'not touching' : 'settling'), style: const TextStyle(fontSize: 12, color: caption));
    return _row(
      first: sensor == 'AF7',
      glyph: GlyphMark(Glyph.dot, colour: contactColour(c), dashed: !counted),
      name: sensor,
      detail: detail,
      end: end,
    );
  }

  Widget _row({required bool first, required Widget glyph, required String name, required Widget detail, required Widget end}) =>
      Container(
        key: Key('fit-$name'),
        padding: const EdgeInsets.symmetric(vertical: 10),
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

/// "Your usual": how far the usual range has come, and the way on to Live.
class UsualCard extends StatelessWidget {
  const UsualCard({super.key, required this.progress, required this.ready, required this.onStart, this.showContinue = false});
  final Progress progress;
  final bool ready; // both forehead sensors have read well for 10 s
  final VoidCallback onStart;
  final bool showContinue;

  @override
  Widget build(BuildContext context) => MCard(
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
          const SizedBox(height: 10),
          Text(
            progress.ready
                ? 'Live compares each reading with it. It is built only from your own sessions, never from other people.'
                : 'Until then MuFuse shows readings but makes no comparisons. Your usual is built only from your own '
                    'sessions, never from other people.',
            style: const TextStyle(fontSize: 12, color: inkSoft, height: 1.55),
          ),
          const SizedBox(height: 16),
          Wrap(spacing: 8, runSpacing: 8, children: [
            MButton('Start', filled: true, onPressed: ready ? onStart : null),
            if (showContinue) MButton('Continue anyway · blood oxygen stays off', ghost: true, onPressed: onStart),
          ]),
          const SizedBox(height: 10),
          const Text(
            '“Continue anyway” appears after 2 minutes. Bad seconds are recorded and marked, never hidden.',
            style: TextStyle(fontSize: 11, color: caption, height: 1.4),
          ),
        ]),
      );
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
      final colour = done ? alphaColour : (now ? alphaColour.withValues(alpha: .4) : paper(.1));
      canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(i * (w + gap), 0, w, size.height), const Radius.circular(4)), fill(colour));
    }
  }

  @override
  bool shouldRepaint(_ProgressPainter old) => old.progress != progress;
}
