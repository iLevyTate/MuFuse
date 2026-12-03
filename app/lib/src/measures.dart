// Every measure the headband gives (023), grouped as a person would look for them, each with a
// plain name, its unit and how its number reads. The ids are the engine's series
// (src/mufuse/features/engine.py `SERIES`; units in features/report.py `_UNITS`); they are never
// shown. Live › All data and the Day view's Show picker read from here. Pure Dart.

import 'dart:math' as math;

enum Shape {
  share, // a share of the signal, shown as a whole percent
  number, // a number with its unit
  mark, // 0 or 1 each second: shown as the share of the last minute's seconds marked
}

class Measure {
  const Measure(
    this.id,
    this.name, {
    this.unit = '',
    this.digits = 2,
    this.shape = Shape.number,
    this.band,
    this.note,
    this.experimental = false,
    this.signed = false,
    this.minSpan,
  });

  final String id; // the engine's series id, never shown
  final String name; // "Alpha share"
  final String unit; // "bpm"; empty for a share or a number without one
  final int digits; // decimals shown
  final Shape shape;
  final String? band; // the rhythm it belongs to, for its colour
  final String? note; // a few words under the name ("mostly muscle here")
  final bool experimental; // "Experimental" beside it wherever it appears (constitution IX)
  final bool signed; // a change around zero: "+0.017"
  final double? minSpan;

  /// The least span a line of it is drawn on, so a second-to-second wobble stays small on screen.
  double get least => minSpan ?? (shape == Shape.number ? (signed ? .06 : 0) : .08);

  /// The number with its unit: "24%", "72 bpm", "+0.017 rel.", "–" when there is none.
  String format(double? v) {
    if (v == null || !v.isFinite) return '–';
    if (shape != Shape.number) return '${(v * 100).round()}%';
    return '${_number(v)}${_unit()}';
  }

  /// A range in the same units: "16–25%", "59–68 bpm", "−0.040 to +0.060 rel.".
  String rangeText((double, double) r) {
    if (shape != Shape.number) return '${(r.$1 * 100).round()}–${(r.$2 * 100).round()}%';
    return signed ? '${_number(r.$1)} to ${_number(r.$2)}${_unit()}' : '${_number(r.$1)}–${_number(r.$2)}${_unit()}';
  }

  String _number(double v) {
    final text = v.abs().toStringAsFixed(digits);
    if (!signed) return v < 0 ? '−$text' : text;
    return '${v < 0 ? '−' : '+'}$text';
  }

  String _unit() => unit.isEmpty ? '' : (unit == '%' ? '%' : ' $unit');

  /// What the Day view's lane says under the name: the unit in words.
  String get laneUnit => switch (shape) {
        Shape.share => '% of the signal',
        Shape.mark => '1: most of the minute',
        Shape.number => unit.isEmpty ? '' : unit,
      };
}

class MeasureGroup {
  const MeasureGroup(this.title, this.lane, this.measures, {this.sensor, this.ears = false, this.note});

  final String title; // "Brain · forehead"
  final String lane; // the Day lane's capitals: "FOREHEAD"
  final List<Measure> measures;
  final String? sensor; // "AF7" for one sensor's group
  final bool ears; // the ear sensors, together or one of them
  final String? note;
}

List<Measure> _sensorMeasures(String s) => [
      for (final band in const ['theta', 'alpha', 'beta'])
        Measure('${s}_${band}_share', '${band[0].toUpperCase()}${band.substring(1)} share', shape: Shape.share, band: band),
      Measure('${s}_exponent', '1/f slope', minSpan: .3),
    ];

const _place = {'AF7': 'left forehead', 'AF8': 'right forehead', 'TP9': 'behind the left ear', 'TP10': 'behind the right ear'};

/// The groups, in the order All data shows them.
final measureGroups = <MeasureGroup>[
  const MeasureGroup('Brain · forehead', 'FOREHEAD', [
    Measure('delta_share', 'Delta share', shape: Shape.share, band: 'delta', note: 'mostly eye movement here'),
    Measure('theta_share', 'Theta share', shape: Shape.share, band: 'theta', note: 'of the 2–40 Hz signal'),
    Measure('alpha_above', 'Alpha above the slope', note: 'log10 over the background; the compared alpha', minSpan: .3),
    Measure('alpha_share', 'Alpha share', shape: Shape.share, band: 'alpha', note: 'of the 2–40 Hz signal'),
    Measure('beta_share', 'Beta share', shape: Shape.share, band: 'beta', note: 'of the 2–40 Hz signal'),
    Measure('gamma_share', 'Gamma share', shape: Shape.share, band: 'gamma', note: 'mostly muscle here'),
    Measure('exponent', '1/f slope', minSpan: .3),
    Measure('alpha_hz', 'Alpha peak', unit: 'Hz', digits: 1, minSpan: 2),
    Measure('alpha_height', 'Alpha peak height', note: 'above the slope, log10', minSpan: .3),
    Measure('fit_r2', 'Slope fit', note: 'fit of the slope, 0 to 1', minSpan: .1),
  ], note: 'AF7 and AF8 together'),
  const MeasureGroup('Brain · behind the ears', 'EARS', [
    Measure('ears_theta_share', 'Theta share', shape: Shape.share, band: 'theta'),
    Measure('ears_alpha_share', 'Alpha share', shape: Shape.share, band: 'alpha'),
    Measure('ears_beta_share', 'Beta share', shape: Shape.share, band: 'beta'),
    Measure('ears_exponent', '1/f slope', minSpan: .3),
    Measure('ears_coverage', 'Read clean', shape: Shape.share, note: 'share of the last 30 s'),
  ], ears: true, note: 'whichever ear sensor read clean, over the last 30 s'),
  for (final s in const ['AF7', 'AF8', 'TP9', 'TP10'])
    MeasureGroup('$s · ${_place[s]}', s, _sensorMeasures(s.toLowerCase()), sensor: s, ears: s.startsWith('TP')),
  const MeasureGroup('Heart', 'HEART', [
    Measure('hr_bpm', 'Heart rate', unit: 'bpm', digits: 0, minSpan: 10),
    Measure('rmssd_ms', 'Beat-to-beat swing', unit: 'ms', digits: 0, experimental: true, minSpan: 20, note: 'reads about 2.3x an ECG'),
  ]),
  const MeasureGroup('Eyes and muscle', 'EYES', [
    Measure('blinks_per_min', 'Blinks', unit: '/min', digits: 0, minSpan: 10),
    Measure('eye_mark', 'Eye movement in the signal', shape: Shape.mark, note: 'share of the last minute'),
    Measure('tension_mark', 'Muscle activity in the signal', shape: Shape.mark, note: 'share of the last minute'),
  ]),
  const MeasureGroup('Blood oxygen', 'BLOOD OXYGEN', [
    Measure('hbo_far', 'Oxygenated, deeper', unit: 'rel.', digits: 3, signed: true, experimental: true),
    Measure('hbo_near', 'Oxygenated, scalp', unit: 'rel.', digits: 3, signed: true, experimental: true),
    Measure('hbr_far', 'Deoxygenated, deeper', unit: 'rel.', digits: 3, signed: true, experimental: true),
    Measure('hbr_near', 'Deoxygenated, scalp', unit: 'rel.', digits: 3, signed: true, experimental: true),
  ], note: "Relative: changes, not levels. On research data it rose at a task's start no more often than chance."),
  const MeasureGroup('Movement', 'MOVEMENT', [
    Measure('acc_g', 'Head movement', unit: 'g', digits: 3, minSpan: .05),
    Measure('gyro_dps', 'Head rotation', unit: '°/s', digits: 1, minSpan: 10),
    Measure('moving', 'Moving', shape: Shape.mark, note: 'share of the last minute'),
  ]),
  const MeasureGroup('Headband', 'HEADBAND', [
    Measure('battery_pct', 'Battery', unit: '%', digits: 0, minSpan: 20),
  ]),
];

/// Every measure, in order.
final allMeasures = [for (final g in measureGroups) ...g.measures];

/// The measure with engine id `id`; null for one this window does not know.
Measure? measureOf(String id) {
  for (final m in allMeasures) {
    if (m.id == id) return m;
  }
  return null;
}

/// The group `id` belongs to.
MeasureGroup? groupOf(String id) {
  for (final g in measureGroups) {
    if (g.measures.any((m) => m.id == id)) return g;
  }
  return null;
}

/// The name with where it comes from, where the name alone would be ambiguous: "Alpha share · AF7",
/// "Alpha share · ears".
String fullName(String id) {
  final m = measureOf(id);
  if (m == null) return id;
  final g = groupOf(id)!;
  if (g.sensor != null) return '${m.name} · ${g.sensor}';
  if (g.ears) return '${m.name} · ears';
  return m.name;
}

/// A scale for `values` with a little room either side, at least `least` wide around their middle,
/// so a flat run or a small wobble is drawn small.
(double, double) roomy(Iterable<double> values, {double least = 0}) {
  final xs = [for (final v in values) if (v.isFinite) v];
  if (xs.isEmpty) return (0, 1);
  var lo = xs.reduce(math.min), hi = xs.reduce(math.max);
  final pad = hi > lo ? (hi - lo) * .12 : math.max(lo.abs() * .05, 1e-3);
  (lo, hi) = (lo - pad, hi + pad);
  if (hi - lo < least) (lo, hi) = ((lo + hi - least) / 2, (lo + hi + least) / 2);
  return (lo, hi);
}
