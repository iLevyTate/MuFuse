// What each EEG sensor shows on a head (015, 018, 036): its contact colour, its word, and a phone's
// signal bars for how well it reads (an ear reads clean only in the seconds it is counted). The
// head itself is the owner's renders (`monitor_renders.dart`, 020).


import 'package:material_ui/material_ui.dart';

import 'monitor_state.dart';
import 'theme.dart';

/// The colour of a sensor's contact. It grades the signal only.
Color contactColour(String? contact) => switch (contact) {
      'good' => scopeGreen,
      'settling' || 'noisy' => fairAmber,
      'none' => clipRed,
      _ => inkFaint,
    };

/// The word for a forehead sensor's contact.
String contactWord(String? contact) => switch (contact) {
      'good' => 'reading',
      'settling' => 'settling',
      'noisy' => 'noisy',
      'none' => 'not touching',
      _ => 'waiting',
    };

/// The one word for a sensor, the same on every screen (ux 030): reading, settling, noisy, not
/// touching, waiting. An ear sensor says "reading" in the seconds it is counted, and "not clean
/// yet" while it touches but is not (018).
String sensorWord(String sensor, String? contact, [bool counted = false]) {
  if (isForehead(sensor)) return contactWord(contact);
  if (counted) return 'reading';
  return contact == 'good' ? 'not clean yet' : contactWord(contact);
}

/// The colour of a sensor as drawn: its contact, except that an ear sensor counted this second is
/// clean, and one touching but not counted is not clean yet. It grades the signal only.
Color sensorColour(String sensor, String? contact, [bool counted = false]) {
  if (isForehead(sensor)) return contactColour(contact);
  if (counted) return scopeGreen;
  return contact == 'good' ? fairAmber : contactColour(contact);
}

/// How many of four signal bars a sensor shows (036), like a phone's: 4 reading clean, 3 settling,
/// 2 touching but noisy or not clean yet, 1 an ear touching on and off (Fit's words for an ear that
/// settles or is noisy, here the noisy one), 0 not touching or nothing yet. The bars grade the
/// signal only, never the person.
int signalBars(String sensor, String? contact, [bool counted = false]) {
  final front = isForehead(sensor);
  if (!front && counted) return 4;
  return switch (contact) {
    'good' => front ? 4 : 2, // an ear touching but not counted this second: not clean yet
    'settling' => 3,
    'noisy' => front ? 2 : 1,
    _ => 0,
  };
}

/// One sensor as drawn: where it sits (degrees from the nose), its colour, word and bars.
class SensorMark {
  const SensorMark(this.name, this.theta, this.colour, this.word, {required this.bars});

  /// The four EEG sensors as drawn for `contact` (sensor → contact state); `counts` says which
  /// sensors count now (the forehead always, an ear only in the seconds it reads clean).
  static List<SensorMark> all(
    String? Function(String sensor) contact, {
    bool Function(String sensor) counts = isForehead,
    String Function(String sensor, String? contact, bool counted)? word,
  }) =>
      [
        for (final (name, theta) in const [('AF7', -42.0), ('AF8', 42.0), ('TP9', -112.0), ('TP10', 112.0)])
          SensorMark(
            name,
            theta,
            sensorColour(name, contact(name), counts(name)),
            (word ?? sensorWord)(name, contact(name), counts(name)),
            bars: signalBars(name, contact(name), counts(name)),
          ),
      ];

  final String name;
  final double theta;
  final Color colour;
  final String word;
  final int bars; // 0 to 4 (`signalBars`)
}
