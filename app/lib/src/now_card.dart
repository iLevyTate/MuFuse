// "Now, against your baseline" (005d decision 7): one row per measure, a dot on a ±3 scale around
// the wearer's own baseline, the engine's word and the value. Never a single score.

import 'package:flutter/material.dart';

import 'strip_state.dart';
import 'theme.dart';

/// The measures shown, in order, with how each value reads. Ear sensors play no part (issue #12).
const rows = <(String, String, String Function(double))>[
  ('blinks_per_min', 'Blink rate', _perMin),
  ('alpha_share', 'Alpha', _share),
  ('theta_share', 'Theta', _share),
  ('hr_bpm', 'Heart rate', _bpm),
  ('rmssd_ms', 'HRV', _ms),
  ('exponent', '1/f slope', _slope),
];

String _perMin(double v) => '${v.round()} /min';
String _share(double v) => '${(v * 100).round()}%';
String _bpm(double v) => '${v.round()} bpm';
String _ms(double v) => '${v.round()} ms';
String _slope(double v) => v.toStringAsFixed(2);

/// Where a z-score sits on the card's scale: 0 at -3, 0.5 at the baseline, 1 at +3.
double dotShare(double z) => ((z.clamp(-3.0, 3.0) + 3) / 6).toDouble();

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
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          const Text('NOW, AGAINST YOUR BASELINE', style: label),
          const Spacer(),
          Text('$good of 2 forehead sensors good', style: label.copyWith(letterSpacing: 0.4)),
        ]),
        const SizedBox(height: 8),
        for (final (series, name, unit) in rows)
          _Row(
            series: series,
            name: name,
            z: state.z[series],
            word: state.words[series],
            value: state.values[series],
            unit: unit,
            shifting: shifting.contains(series),
          ),
      ]),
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
  });

  final String series;
  final String name;
  final double? z;
  final String? word;
  final double? value;
  final String Function(double) unit;
  final bool shifting;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 27,
        child: Row(children: [
          SizedBox(width: 96, child: Text(name, style: const TextStyle(fontSize: 13, color: inkSoft))),
          Expanded(child: _Scale(series: series, z: z, shifting: shifting)),
          const SizedBox(width: 14),
          SizedBox(
            width: 104,
            child: Text(
              z == null ? 'learning' : (word ?? ''),
              style: TextStyle(fontSize: 13, color: z == null ? inkFaint : ink, fontWeight: z == null ? FontWeight.w400 : FontWeight.w500),
            ),
          ),
          SizedBox(
            width: 64,
            child: Text(
              value == null ? '–' : unit(value!),
              textAlign: TextAlign.right,
              style: const TextStyle(fontFamily: mono, fontSize: 11.5, color: inkFaint),
            ),
          ),
        ]),
      );
}

class _Scale extends StatelessWidget {
  const _Scale({required this.series, required this.z, required this.shifting});

  final String series;
  final double? z;
  final bool shifting;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final w = box.maxWidth;
        return Stack(key: Key('scale:$series'), alignment: Alignment.centerLeft, children: [
          const SizedBox(height: 18, width: double.infinity), // the scale's size; the rest sits inside it
          Positioned(
            left: 0,
            right: 0,
            child: Container(height: 2, decoration: BoxDecoration(color: hairline, borderRadius: BorderRadius.circular(2))),
          ),
          Positioned(
            left: w * dotShare(-1),
            width: w * (dotShare(1) - dotShare(-1)),
            child: Container(height: 10, decoration: BoxDecoration(color: surface, borderRadius: BorderRadius.circular(6))),
          ),
          Positioned(left: w / 2 - 0.75, child: Container(width: 1.5, height: 14, color: const Color(0x40F3F1EC))),
          if (z != null)
            Positioned(
              left: w * dotShare(z!) - 5,
              child: Container(
                key: Key('pt:$series'),
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: shifting ? phosphorAmber : ink,
                  shape: BoxShape.circle,
                  boxShadow: shifting ? [BoxShadow(color: phosphorAmber.withValues(alpha: 0.7), blurRadius: 10)] : null,
                ),
              ),
            ),
        ]);
      });
}
