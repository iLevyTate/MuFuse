// "Now, against your baseline" (005d decision 7): one row per measure, a dot on a ±3 scale around
// the wearer's own baseline, the engine's word and the value. Never a single score.
// 2026-12-02 (the owner's first sitting): the value sits beside its name, the scale is named at
// its ends and kept to a readable width, a dot at either end is drawn whole, and a measure still
// learning shows its value with a plain track.

import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'monitor_paint.dart';
import 'monitor_state.dart' show timesBackground;
import 'strip_state.dart';
import 'theme.dart';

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

/// Where a z-score sits on the card's scale: 0 at -3, 0.5 at the baseline, 1 at +3.
double dotShare(double z) => ((z.clamp(-3.0, 3.0) + 3) / 6).toDouble();

const _nameW = 92.0;
const _valueW = 70.0;
const _wordW = 112.0;
const _scaleMax = 360.0; // wider says nothing more, and pulls the word away from its value
const _dot = 10.0;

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
                  const Text('NOW, AGAINST THE LAST HALF HOUR', style: label), // 038: not the usual range
                  const Spacer(),
                  Text('$good of 2 forehead sensors good', style: label.copyWith(letterSpacing: 0.4)),
                ],
              ),
              const SizedBox(height: 8),
              _Axis(scaleW: scaleW),
              for (final (series, name, unit) in rows)
                _Row(
                  series: series,
                  name: name,
                  z: state.z[series],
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

/// The scale's ends, named once above the rows.
class _Axis extends StatelessWidget {
  const _Axis({required this.scaleW});
  final double scaleW;

  @override
  Widget build(BuildContext context) {
    const style = TextStyle(fontFamily: mono, fontSize: 10, color: caption, letterSpacing: .3);
    return Row(
      children: [
        const SizedBox(width: _nameW + _valueW + 18),
        SizedBox(
          key: const Key('now-axis'),
          width: scaleW,
          child: const Row(
            children: [
              Text('below', style: style),
              Spacer(),
              Text('usual', style: style),
              Spacer(),
              Text('above', style: style),
            ],
          ),
        ),
      ],
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({
    required this.series,
    required this.name,
    required this.z,
    required this.word,
    required this.value,
    required this.unit,
    required this.shifting,
    required this.scaleW,
  });

  final String series;
  final String name;
  final double? z;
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
            child: _Scale(series: series, z: z, shifting: shifting),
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

class _Scale extends StatelessWidget {
  const _Scale({required this.series, required this.z, required this.shifting});

  final String series;
  final double? z;
  final bool shifting;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      // The track runs between the dot's half-widths, so a dot at either end is drawn whole.
      const inset = _dot / 2 + 2;
      final w = box.maxWidth - 2 * inset;
      double at(double share) => inset + w * share;
      final learning = z == null;
      return Stack(
        key: Key('scale:$series'),
        alignment: Alignment.centerLeft,
        children: [
          const SizedBox(height: 18, width: double.infinity), // the scale's size; the rest sits inside it
          Positioned(
            left: inset,
            right: inset,
            child: Container(
              height: 2,
              decoration: BoxDecoration(color: hairline, borderRadius: BorderRadius.circular(2)),
            ),
          ),
          if (!learning) ...[
            Positioned(
              left: at(dotShare(-1)),
              width: w * (dotShare(1) - dotShare(-1)),
              child: Container(
                height: 10,
                decoration: BoxDecoration(color: paper(.09), borderRadius: BorderRadius.circular(6)),
              ),
            ),
            Positioned(
              left: at(.5) - 0.75,
              child: Container(width: 1.5, height: 14, color: paperBase.withValues(alpha: .25)),
            ),
            Positioned(
              left: at(dotShare(z!)) - _dot / 2,
              child: Container(
                key: Key('pt:$series'),
                width: _dot,
                height: _dot,
                decoration: BoxDecoration(
                  color: shifting ? accent : ink,
                  shape: BoxShape.circle,
                  boxShadow: shifting ? [BoxShadow(color: accent.withValues(alpha: 0.6), blurRadius: 8)] : null,
                ),
              ),
            ),
          ],
        ],
      );
    },
  );
}
