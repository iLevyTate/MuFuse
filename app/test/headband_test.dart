// 045: the strip says when the headband is found, off a while, or back, as a notification; it can
// stop the engine, and start it again where one is bundled.

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mufuse_strip/src/controller.dart';
import 'package:mufuse_strip/src/serve_file.dart';
import 'package:mufuse_strip/src/strip_bar.dart';
import 'package:mufuse_strip/src/strip_state.dart';
import 'package:mufuse_strip/src/theme.dart';

import 'demo_film_test.dart' show FilmLink;
import 'examples.dart';
import 'fonts.dart';

const live = StripState(connected: true, sensors: {'AF7': 'good', 'AF8': 'good'}, link: 'streaming', elapsed: 60, line: 'alpha usual');

Future<void> pumpBar(WidgetTester tester, StripState state, {bool engineRunning = true, VoidCallback? onStop, VoidCallback? onStart}) =>
    tester.pumpWidget(MaterialApp(
      theme: stripTheme(),
      home: Material(
        color: canvas,
        child: SizedBox(
          width: 900,
          child: StripBar(
            state: state,
            engineRunning: engineRunning,
            onCheckIn: () {},
            onChat: () {},
            onMark: () async => null,
            onSnooze: () {},
            onStop: onStop,
            onStart: onStart,
          ),
        ),
      ),
    ));

void main() {
  setUpAll(loadFonts);

  test('while the engine waits for the headband the dot is grey and says so', () {
    final s = reduce(const StripState(), {
      ...example('status'),
      'link': 'waiting',
      'sensors': <String, String>{},
      'line': 'looking for the headband · turn it on',
    });
    expect(s.quality, Quality.waiting); // no headband is not a poor signal
    expect(s.qualityText, 'no headband');
    expect(s.line, 'looking for the headband · turn it on');
  });

  test('a headband message is shown as a notification, and only those', () async {
    final link = FilmLink();
    final shown = <String>[];
    final c = StripController(
      find: () async => const ServeInfo(port: 1, token: 't', version: 1),
      connect: (_) => link,
      notify: (text) async => shown.add(text),
    );
    unawaited(c.run());
    link.messages
      ..add(example('hello'))
      ..add(example('headband'))
      ..add(example('status'))
      ..add({...example('headband'), 'state': 'off', 'text': 'Headband off · paused, recording resumes when it is back'});
    await pumpEventQueue();
    expect(shown, ['Headband found · recording', 'Headband off · paused, recording resumes when it is back']);
    c.dispose();
    await link.messages.close();
  });

  test('stop asks the engine to stop', () async {
    final link = FilmLink();
    final c = StripController(find: () async => const ServeInfo(port: 1, token: 't', version: 1), connect: (_) => link, notify: (_) async {});
    unawaited(c.run());
    link.messages.add(example('hello'));
    await pumpEventQueue();
    expect(await c.stop(), isNull);
    expect(link.sent.last, {'type': 'stop'});
    c.dispose();
    await link.messages.close();
  });

  testWidgets('the stop button is there with a way to stop, and calls it', (tester) async {
    var stopped = 0;
    await pumpBar(tester, live, onStop: () => stopped++);
    await tester.tap(find.byTooltip('stop recording: end the session and close the engine'));
    expect(stopped, 1);
  });

  testWidgets('without a way to stop there is no stop button', (tester) async {
    await pumpBar(tester, live);
    expect(find.byKey(const Key('stop')), findsNothing);
  });

  testWidgets('with no engine and a bundled one to start, a Start button starts it', (tester) async {
    var started = 0;
    await pumpBar(tester, const StripState(), engineRunning: false, onStart: () => started++);
    expect(find.text('Engine not running'), findsOneWidget);
    await tester.tap(find.byKey(const Key('start')));
    expect(started, 1);
  });

  testWidgets('in development there is no Start button, only the command', (tester) async {
    await pumpBar(tester, const StripState(), engineRunning: false);
    expect(find.byKey(const Key('start')), findsNothing);
    expect(find.text(startCommand), findsOneWidget);
  });
}
