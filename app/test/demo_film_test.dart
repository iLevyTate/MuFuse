// The demo film (024): the monitor window with a simulated stream playing into it, a frame every
// 1/8 s into build/film/, and what happens when into build/film/script.txt. Nothing on the
// screen, mouse or keyboard is used. Runs only when asked:
//
//   MUFUSE_FILM=1 flutter test test/demo_film_test.dart
//   uv run --with pillow python scripts/demo/make_film.py OUT.mp4

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mufuse_strip/src/monitor_state.dart';

import 'fonts.dart';
import 'monitor_fixture.dart';
import 'monitor_rig.dart';

const fps = 8;
const scale = 1.25; // 1280 x 830 window -> 1600 x 1038 frames

void main() {
  setUpAll(loadFonts);

  testWidgets('demo film', skip: !Platform.environment.containsKey('MUFUSE_FILM'), (tester) async {
    final dir = Directory('build/film');
    if (dir.existsSync()) dir.deleteSync(recursive: true);
    dir.createSync(recursive: true);
    final script = StringBuffer();
    final boundary = GlobalKey();
    final rig = Rig(replayedState().copyWith(day: () => Day.of(dayOf())));
    await rig.pump(tester, boundary: boundary, today: '2023-11-14');

    var frame = 0;
    var later = 0; // whole seconds of the stream played past `now`
    var contact = const {'AF7': 'good', 'AF8': 'good', 'TP9': 'good', 'TP10': 'settling'};
    var live = true;
    final last = <String, double>{};
    for (final m in replay()) {
      final type = m['type'] as String;
      final t = (m['t'] as num?)?.toDouble() ?? 0;
      if (t > (last[type] ?? 0)) last[type] = t;
    }
    final raws = <Map<String, dynamic>>[];

    Future<void> images() => tester.runAsync(() async {
          for (final e in find.byType(Image).evaluate()) {
            await precacheImage((e.widget as Image).image, e);
          }
        });

    // One more second of the stream: its second, its measures and status now, raw in quarters.
    void nextSecond() {
      later++;
      for (final m in replay(upTo: 120 + later, contact: contact)) {
        final type = m['type'] as String;
        if (!const {'monitor_second', 'features', 'status', 'monitor_raw'}.contains(type)) continue;
        final t = (m['t'] as num).toDouble();
        if (t <= (last[type] ?? 0)) continue;
        last[type] = t;
        if (type == 'monitor_raw') {
          raws.add(m);
        } else {
          rig.state.value = reduceMonitor(rig.state.value, m);
        }
      }
    }

    Future<void> shot() async {
      if (live) {
        if (frame % fps == 0) nextSecond();
        if (frame % 2 == 0 && raws.isNotEmpty) rig.state.value = reduceMonitor(rig.state.value, raws.removeAt(0));
      }
      await tester.pump(const Duration(milliseconds: 1000 ~/ fps));
      expect(tester.takeException(), isNull);
      final name = 'build/film/${frame.toString().padLeft(5, '0')}.png';
      await tester.runAsync(() async {
        final render = boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final image = await render.toImage(pixelRatio: scale);
        final png = await image.toByteData(format: ui.ImageByteFormat.png);
        File(name).writeAsBytesSync(png!.buffer.asUint8List());
      });
      frame++;
    }

    Future<void> hold(double seconds) async {
      for (var i = 0; i < (seconds * fps).round(); i++) {
        await shot();
      }
    }

    void scene(String title, String caption) => script.writeln('scene\t$frame\t$title\t$caption');

    Future<void> tap(Finder f) async {
      final at = tester.getCenter(f.first);
      script.writeln('tap\t$frame\t${at.dx * scale}\t${at.dy * scale}');
      await tester.tap(f.first);
      await tester.pump();
      await images();
    }

    Finder key(String k) => find.byKey(Key(k));

    await images();
    scene('Live', 'Your brain rhythms as they happen, against your own usual.');
    await hold(9);

    scene('Brain map', "Each sensor's rhythm on your head. Grey is your usual; colour is the change.");
    await tap(key('tab-Map'));
    await hold(7);

    scene('Behind the ears', 'The ear sensors count too, in the seconds they read clean.');
    await tap(key('tab-Behind the ears'));
    await hold(6);

    scene('Signals', 'The raw signal, your heart and blood oxygen (Experimental), live.');
    await tap(key('tab-Signals'));
    await hold(7);

    scene('All data', 'Every measure the headband gives, each against your usual.');
    await tap(key('tab-All data'));
    await hold(2.5);
    for (var i = 0; i < 4 * fps; i++) {
      await tester.drag(key('all-data'), const Offset(0, -45));
      await shot();
    }
    await hold(1.5);

    scene('Write a note', 'Press n any time. The note is kept with this moment of your signal.');
    await tap(key('tab-Overview'));
    await tap(key('write-note'));
    await hold(.5);
    const words = 'Reading the report, finally focused.';
    for (var i = 1; i <= words.length; i++) {
      await tester.enterText(key('note-field'), words.substring(0, i));
      if (i.isEven) await shot();
    }
    await hold(1);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await hold(3);

    scene('Fit', 'Where each sensor sits, and what to fix. Here the right ear sensor settles in.');
    contact = const {'AF7': 'good', 'AF8': 'good', 'TP9': 'good', 'TP10': 'noisy'};
    await tap(key('tab-Fit'));
    await hold(4);
    contact = const {'AF7': 'good', 'AF8': 'good', 'TP9': 'good', 'TP10': 'settling'};
    await hold(3);
    contact = const {'AF7': 'good', 'AF8': 'good', 'TP9': 'good', 'TP10': 'good'};
    await hold(3);

    // Try it runs on the engine clock: 2 minutes of the eyes run, shown 8 times faster.
    scene('Try it', 'Small experiments on your own signal: close your eyes, see what alpha does.');
    await tap(key('tab-Try it'));
    await hold(2.5);
    await tap(key('guess-rise'));
    await hold(1.5);
    await tap(key('try-start'));
    live = false;
    scene('Try it', 'Eyes closed vs open, three rounds (shown 8 times faster).');
    final start = now + later;
    for (var k = 1; k <= 120; k++) {
      rig.state.value = tick(rig.state.value, start + k, alpha: eyesAlpha(k), earsAlpha: earsEyesAlpha(k));
      await shot();
    }
    scene('Try it', 'The result, in your own numbers. Nothing is judged.');
    await hold(4);

    scene('Your day', 'Your notes and check-ins beside what your signal did around them.');
    await tap(key('tab-Look back'));
    await hold(3);
    await tap(key('note-flag-1'));
    await hold(4);

    scene('Learn', 'What each rhythm is, what moves it, and how far to trust it.');
    await tap(key('tab-Learn'));
    await hold(5);

    scene('Private', 'Everything stays on this computer, encrypted. Export or delete in one step.');
    await tap(key('settings'));
    await hold(5);

    script.writeln('end\t$frame');
    File('build/film/script.txt').writeAsStringSync(script.toString());
  }, timeout: const Timeout(Duration(minutes: 30)));
}
