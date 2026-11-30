// What each EEG sensor shows on a head (015, 018): its contact colour, its word, and a dashed ring
// in the seconds an ear sensor does not read clean. The head itself is the owner's renders
// (`monitor_renders.dart`, 020); nothing here is coloured by activity, since four sensors cannot
// make a map.


import 'package:flutter/material.dart';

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
      'none' => 'no reading',
      _ => 'waiting',
    };

/// The word for any sensor on Live. An ear sensor says "reading" in the seconds it is counted, and
/// "not clean yet" while it touches but is not (018).
String sensorWord(String sensor, String? contact, [bool counted = false]) {
  if (isForehead(sensor)) return contactWord(contact);
  if (counted) return 'reading';
  return switch (contact) {
    'good' => 'not clean yet',
    'settling' || 'noisy' => 'dropping out',
    'none' => 'not touching',
    _ => 'waiting',
  };
}

/// The colour of a sensor as drawn: its contact, except that an ear sensor counted this second is
/// clean, and one touching but not counted is not clean yet. It grades the signal only.
Color sensorColour(String sensor, String? contact, [bool counted = false]) {
  if (isForehead(sensor)) return contactColour(contact);
  if (counted) return scopeGreen;
  return contact == 'good' ? fairAmber : contactColour(contact);
}

/// One sensor as drawn: where it sits (degrees from the nose), its colour, word and ring.
class SensorMark {
  const SensorMark(this.name, this.theta, this.colour, this.word, {required this.dashed});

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
            dashed: !counts(name), // an ear sensor in the seconds it does not read clean
          ),
      ];

  final String name;
  final double theta;
  final Color colour;
  final String word;
  final bool dashed;
}
