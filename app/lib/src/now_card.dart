// "Now, against your baseline" (005d decision 7): one row per measure, a line of its last two
// minutes on a ±3 scale around the wearer's own baseline (046; a dot on a track read as a slider),
// the engine's word and the value. Never a single score.
// 2026-12-02 (the owner's first sitting): the value sits beside its name, the scale is named at
// its ends and kept to a readable width, a dot at either end is drawn whole, and a measure still
// learning shows its value with a plain track.

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'monitor_state.dart' show timesBackground;
import 'strip_state.dart';
import 'theme.dart';
import 'trend_line.dart';

/// The measures shown, in order, with how each value reads. Ear sensors play no part (issue #12);
/// nor does the beat-to-beat swing, which reads high from the forehead light (039).
const rows = <(String, String, String Function(double))>[
  ('blinks_per_min', 'Blink rate', _perMin),
  ('alpha_above', 'Alpha', timesBackground), // 039: above the background slope, not a share
  ('theta_share', 'Theta', _share),
  ('hr_bpm', 'Heart rate', _bpm),
  ('exponent', '1/f slope', _slope),
];

String _perMin(double v) => '${v.round()} /min';
String _share(double v) => '${(v * 100).round()}%';
String _bpm(double v) => '${v.round()} bpm';
String _slope(double v) => v.toStringAsFixed(2);

const _nameW = 92.0;
const _valueW = 70.0;
const _wordW = 112.0;
const _scaleMax = 360.0; // wider says nothing more, and pulls the word away from its value

class NowCard extends StatelessWidget {
  const NowCard({super.key, required this.state});

  final StripState state;

  @override
  Widget build(BuildContext context) {
    final good = StripState.forehead.where((s) => state.sensors[s] == 'good').length;
    final shifting = state.shifting;
    return Container(
      key: const Key('now-card'),
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 10),
      decoration: const BoxDecoration(color: surface, borderRadius: BorderRadius.all(Radius.circular(16))),
      child: LayoutBuilder(
        builder: (context, box) {
          final scaleW = math.min(_scaleMax, math.max(120.0, box.maxWidth - _nameW - _valueW - _wordW - 36));
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  const Text('NOW, AGAINST THE LAST HALF HOUR · LAST 2 MIN', style: label), // 038: not the usual range
                  const Spacer(),
                  Text('$good of 2 forehead sensors good', style: label.copyWith(letterSpacing: 0.4)),
                ],
              ),
              const SizedBox(height: 8),
              for (final (series, name, unit) in rows)
                _Row(
                  series: series,
                  name: name,
                  z: state.z[series],
                  trail: state.zTrail[series] ?? const [],
                  word: state.words[series],
                  value: state.values[series],
                  unit: unit,
                  shifting: shifting.contains(series),
                  scaleW: scaleW,
                ),
            ],
          );
        },
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({
    required this.series,
    required this.name,
    required this.z,
    required this.trail,
    required this.word,
    required this.value,
    required this.unit,
    required this.shifting,
    required this.scaleW,
  });

  final String series;
  final String name;
  final double? z;
  final List<double?> trail;
  final String? word;
  final double? value;
  final String Function(double) unit;
  final bool shifting;
  final double scaleW;

  @override
  Widget build(BuildContext context) {
    final learning = z == null;
    return SizedBox(
      height: 27,
      child: Row(
        children: [
          SizedBox(
            width: _nameW,
            child: Text(name, style: const TextStyle(fontSize: 13, color: inkSoft)),
          ),
          SizedBox(
            width: _valueW,
            child: Text(
              value == null ? '–' : unit(value!),
              key: Key('value:$series'),
              textAlign: TextAlign.right,
              style: TextStyle(fontFamily: mono, fontSize: 12, color: value == null ? caption : ink),
            ),
          ),
          const SizedBox(width: 18),
          SizedBox(
            width: scaleW,
            child: _Line(series: series, z: z, trail: trail, shifting: shifting),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              learning ? (value == null ? 'learning' : 'learning baseline') : (word ?? ''),
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 13, color: learning ? caption : (shifting ? accent : ink), fontWeight: learning ? FontWeight.w400 : FontWeight.w500),
            ),
          ),
        ],
      ),
    );
  }
}

/// The measure's last two minutes against the half-hour baseline: the band is "about the same"
/// (|z| < 1), the dot at the end is now. Still learning: no band and no line.
class _Line extends StatelessWidget {
  const _Line({required this.series, required this.z, required this.trail, required this.shifting});

  final String series;
  final double? z;
  final List<double?> trail;
  final bool shifting;

  static const _tones = {'alpha_above': alphaColour, 'theta_share': thetaColour};

  @override
  Widget build(BuildContext context) {
    final learning = z == null;
    final points = learning ? const <double?>[] : (trail.isEmpty ? [z] : trail);
    return SizedBox(
      key: Key('scale:$series'),
      height: 26,
      child: CustomPaint(
        painter: TrendPainter(
          points,
          learning ? null : -1.0,
          learning ? null : 1.0,
          shifting ? accent : (_tones[series] ?? inkBody),
          floor: -3,
          ceiling: 3,
        ),
      ),
    );
  }
}
