import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mufuse_strip/src/strip_state.dart';

import 'examples.dart';

Map<String, dynamic> status(Map<String, String> sensors, {String line = 'blinks usual', Object? open}) => {
      ...example('status'),
      'sensors': sensors,
      'line': line,
      'link': 'streaming',
      'elapsed': 125.4,
      'open_checkin': open,
    };

void main() {
  test('every stored example is read without error, session last', () {
    final types = [
      for (final f in examplesDir.listSync().whereType<File>())
        if (f.path.endsWith('.json')) f.uri.pathSegments.last.replaceAll('.json', ''),
    ]..sort((a, b) => (a == 'session' ? 1 : 0).compareTo(b == 'session' ? 1 : 0));
    expect(types, containsAll(['hello', 'status', 'checkin', 'checkin_closed', 'session']));
    var s = const StripState();
    for (final type in types) {
      s = reduce(s, example(type));
    }
    expect(s.connected, isTrue);
    expect(s.ended, isTrue);
  });

  test('hello connects and takes the device and question', () {
    final s = reduce(const StripState(), example('hello'));
    expect((s.connected, s.device, s.question), (true, 'SimulatedAthena', "What's on your mind?"));
  });

  test('status sets the clock and the line, word for word', () {
    final s = reduce(const StripState(), status({'AF7': 'good', 'AF8': 'good'}, line: 'blinks higher · alpha usual'));
    expect(s.clock, '02:05');
    expect(s.line, 'blinks higher · alpha usual');
    expect((s.quality, s.qualityText), (Quality.good, 'forehead reading'));
  });

  test('the dot grades the forehead signal and names the sensor to fix', () {
    StripState after(Map<String, String> sensors) => reduce(const StripState(), status(sensors));
    expect(after({'AF7': 'none', 'AF8': 'good'}).quality, Quality.fair);
    expect(after({'AF7': 'none', 'AF8': 'good'}).qualityText, 'fix AF7');
    expect(after({'AF7': 'noisy', 'AF8': 'none'}).quality, Quality.poor);
    expect(after({'AF7': 'noisy', 'AF8': 'none'}).qualityText, 'fix AF8');
    expect(after({'AF7': 'settling', 'AF8': 'noisy'}).quality, Quality.fair);
    expect(after({}).quality, Quality.waiting);
    // The ear sensors never change the dot (issue #12).
    expect(after({'TP9': 'none', 'AF7': 'good', 'AF8': 'good', 'TP10': 'none'}).quality, Quality.good);
  });

  test('a check-in opens with its answers in the order sent, and closes on its own id only', () {
    final asked = example('checkin');
    var s = reduce(const StripState(connected: true), asked);
    expect(s.checkin!.answers, asked['answers']);
    s = reduce(s, {'v': 1, 'type': 'checkin_closed', 'id': -1, 'answered': true});
    expect(s.checkin, isNotNull);
    s = reduce(s, {...example('checkin_closed'), 'id': asked['id']});
    expect(s.checkin, isNull);
  });

  test('a status without an open check-in clears a missed close', () {
    var s = reduce(const StripState(connected: true), example('checkin'));
    s = reduce(s, status({'AF7': 'good', 'AF8': 'good'}, open: s.checkin!.id));
    expect(s.checkin, isNotNull);
    s = reduce(s, status({'AF7': 'good', 'AF8': 'good'}));
    expect(s.checkin, isNull);
  });

  test('another version or an unknown type changes nothing', () {
    const s = StripState(connected: true, line: 'x');
    expect(identical(reduce(s, {'v': 2, 'type': 'hello'}), s), isTrue);
    expect(identical(reduce(s, {'v': 1, 'type': 'dance'}), s), isTrue);
  });

  test('a chat message is kept word for word with its source and cloud flag', () {
    final said = example('chat');
    final s = reduce(const StripState(connected: true), said);
    final line = s.chat.single;
    expect(line.text, said['text']); // never re-worded
    expect((line.role, line.source, line.model, line.cloud), ('assistant', 'template', null, false));
    final cloudy = reduce(s, {...said, 'cloud': true, 'source': 'model', 'model': 'claude-opus-5-5'});
    expect(cloudy.chat.last.cloud, isTrue);
  });

  test('hello says whether the cloud model is on', () {
    expect(reduce(const StripState(), {...example('hello'), 'cloud': true}).cloud, isTrue);
    expect(reduce(const StripState(cloud: true), example('hello')).cloud, isFalse);
  });

  test('the chat keeps its newest lines only', () {
    var s = const StripState();
    for (var i = 0; i < StripState.chatKept + 5; i++) {
      s = s.withLine(ChatLine(role: 'you', text: '$i'));
    }
    expect(s.chat.length, StripState.chatKept);
    expect(s.chat.last.text, '${StripState.chatKept + 4}');
  });

  test('a long session shows hours', () {
    expect(const StripState(elapsed: 3725).clock, '1:02:05');
  });

  // 005d: the now-card and the horizon.

  test('features keep each z and the engine word, word for word', () {
    final s = reduce(const StripState(), {
      ...example('features'),
      'z': {'blinks_per_min': 2.4, 'hr_bpm': null},
      'words': {'blinks_per_min': 'higher', 'hr_bpm': null},
      'values': {'blinks_per_min': 31.0, 'hr_bpm': null},
    });
    expect(s.values['blinks_per_min'], 31.0);
    expect(s.z['blinks_per_min'], 2.4);
    expect(s.z.containsKey('hr_bpm'), isTrue);
    expect(s.z['hr_bpm'], isNull);
    expect(s.words['blinks_per_min'], 'higher');
  });

  test('status places the session on the engine clock', () {
    final s = reduce(const StripState(), {...status({'AF7': 'good'}), 't': 1000.0, 'elapsed': 40.0});
    expect((s.started, s.now), (960.0, 1000.0));
  });

  test('an observation becomes a shift on the timeline, open until it ends', () {
    final started = {
      ...example('observation'),
      'state': 'start',
      'series': 'blinks_per_min',
      'since': 1000.0,
      't': 1015.0,
    };
    var s = reduce(const StripState(), started);
    expect(s.moments.single.kind, MomentKind.shift);
    expect((s.moments.single.start, s.moments.single.end), (1000.0, null));
    expect(s.shifting, {'blinks_per_min'});

    s = reduce(s, {...started, 'state': 'end', 't': 1090.0});
    expect((s.moments.single.start, s.moments.single.end), (1000.0, 1090.0));
    expect(s.shifting, isEmpty);
  });

  test('a check-in and a mark are moments too', () {
    var s = reduce(const StripState(), {...example('checkin'), 't': 1200.0});
    s = s.withMark(1210.0);
    expect([for (final m in s.moments) (m.kind, m.start)], [(MomentKind.checkin, 1200.0), (MomentKind.mark, 1210.0)]);
  });

  test('an insight joins the chat with its title and tier as a tag', () {
    final s = reduce(const StripState(), example('insight'));
    final line = s.chat.single;
    expect(line.text, example('insight')['text']); // as sent
    expect(line.tag, 'Attention drift · speculative');
  });

  test('a shift check-in carries its change prompt; others carry none', () {
    const prompt = "Alpha has been higher than your last half hour for the last 15 seconds. What's going on?";
    var s = reduce(const StripState(), {...example('checkin'), 'source': 'shift', 'prompt': prompt});
    expect(s.checkin!.prompt, prompt);
    s = reduce(const StripState(), example('checkin'));
    expect(s.checkin!.prompt, isNull);
  });

  test('hello says whether the prompt tone is on', () {
    expect(reduce(const StripState(), example('hello')).tone, isTrue);
    expect(reduce(const StripState(), {...example('hello'), 'tone': false}).tone, isFalse);
  });

  test('features keep the last two minutes of each z for the Now card (046)', () {
    var s = const StripState();
    for (var i = 0; i < zTrailKept + 5; i++) {
      s = reduce(s, {
        'v': 1,
        'type': 'features',
        'values': {'hr_bpm': 70.0},
        'z': {'hr_bpm': i.toDouble(), 'alpha_above': null},
        'words': {'hr_bpm': 'steady'},
      });
    }
    expect(s.zTrail['hr_bpm'], hasLength(zTrailKept));
    expect(s.zTrail['hr_bpm']!.last, zTrailKept + 4.0);
    expect(s.zTrail['alpha_above']!.last, isNull);
  });
}
