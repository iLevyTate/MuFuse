// The demo film (024, 027): first the desk strip noticing a change, asking about it and talking
// it through in the chat; then every view of the monitor window with a simulated stream playing
// into it. 30 frames a second into build/film/strip/, build/film/window1/ and build/film/window2/
// (028), with what happens when in each folder's script.txt. Nothing on the screen, mouse or keyboard is used, and the
// chat's replies are examples (each passes chat/filter.py). Runs only when asked:
//
//   MUFUSE_FILM=1 flutter test test/demo_film_test.dart
//   uv run --with pillow python scripts/demo/make_video.py OUT.mp4

import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mufuse_strip/src/controller.dart';
import 'package:mufuse_strip/src/monitor_state.dart';
import 'package:mufuse_strip/src/serve_file.dart';
import 'package:mufuse_strip/src/strip_view.dart';

import 'examples.dart';
import 'fonts.dart';
import 'monitor_fixture.dart';
import 'monitor_rig.dart';

const fps = 30;

/// The chat's replies in the film: examples of the local model's answers, each passing the filter.
const replyWhat = 'In the last minute, alpha at your forehead rose above your usual range. Heart rate stayed '
    'within your usual. Alpha often rises when the eyes rest or attention drifts from the screen, '
    'though people differ. Does that fit anything you noticed?';
const replyThanks = 'Thanks. Your answer is kept with this moment. Next time alpha rises like this, Look '
    'back shows both on your Day, so you can compare them.';

/// Frames of one RepaintBoundary into `dir`, with the script beside them.
class Camera {
  Camera(this.tester, this.boundary, this.dir, this.scale) {
    final d = Directory(dir);
    if (d.existsSync()) d.deleteSync(recursive: true);
    d.createSync(recursive: true);
  }
  final WidgetTester tester;
  final GlobalKey boundary;
  final String dir;
  final double scale;
  final script = StringBuffer();
  var frame = 0;
  void Function()? everyFrame; // the stream's next piece, before each frame is drawn

  Future<void> shot() async {
    everyFrame?.call();
    await tester.pump(const Duration(milliseconds: 1000 ~/ fps));
    expect(tester.takeException(), isNull);
    final name = '$dir/${frame.toString().padLeft(5, '0')}.png';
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

  Future<void> images() => tester.runAsync(() async {
        for (final e in find.byType(Image).evaluate()) {
          await precacheImage((e.widget as Image).image, e);
        }
      });

  Future<void> tap(Finder f) async {
    final box = boundary.currentContext!.findRenderObject()! as RenderBox;
    final at = box.globalToLocal(tester.getCenter(f.first));
    script.writeln('tap\t$frame\t${at.dx * scale}\t${at.dy * scale}');
    await tester.tap(f.first);
    await tester.pump();
    await images();
  }

  /// Typed at about 20 letters a second.
  Future<void> type(Finder field, String words) async {
    for (var i = 1; i <= words.length; i++) {
      await tester.enterText(field, words.substring(0, i));
      await shot();
      if (i.isEven) await shot();
    }
  }

  void end() {
    script.writeln('end\t$frame');
    File('$dir/script.txt').writeAsStringSync(script.toString());
  }
}

/// The strip's engine in the film: messages handed over as the script goes, commands answered ok.
class FilmLink implements EngineLink {
  final messages = StreamController<Map<String, dynamic>>();
  final sent = <Map<String, Object?>>[];

  @override
  Stream<Map<String, dynamic>> events() => messages.stream;

  @override
  Future<Map<String, dynamic>> command(Map<String, Object?> body) async {
    sent.add(body);
    return {'v': 1, 'type': 'ok'};
  }

  @override
  void close() {}
}

Finder key(String k) => find.byKey(Key(k));

void main() {
  setUpAll(loadFonts);
  final skip = !Platform.environment.containsKey('MUFUSE_FILM');

  testWidgets('demo film: the strip notices, asks, and talks it through', skip: skip, (tester) async {
    tester.view.physicalSize = const Size(824, 620);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final link = FilmLink();
    final c = StripController(find: () async => const ServeInfo(port: 1, token: 't', version: 1), connect: (_) => link);
    unawaited(c.run());
    final boundary = GlobalKey();
    await tester.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: stripTheme(),
      home: Align(
        alignment: Alignment.topCenter,
        child: RepaintBoundary(
          key: boundary,
          child: ListenableBuilder(
            listenable: c,
            builder: (_, _) => StripView(
              state: c.state,
              engineRunning: c.engineRunning,
              onCheckIn: c.checkIn,
              onMark: c.mark,
              onSnooze: c.snooze,
              onAnswer: c.answer,
              chatOpen: c.chatOpen,
              onChat: c.toggleChat,
              onAsk: c.ask,
              onCloud: c.setCloud,
              onTone: c.setTone,
              onNotNow: c.notNow,
            ),
          ),
        ),
      ),
    ));
    final cam = Camera(tester, boundary, 'build/film/strip', 2);
    var elapsed = 1265.0;
    var line = 'alpha within your usual';
    int? open; // the check-in the engine holds open
    cam.everyFrame = () {
      if (cam.frame % fps == 0) {
        elapsed += 1;
        link.messages.add({...example('status'), 'sensors': {'AF7': 'good', 'AF8': 'good'}, 'elapsed': elapsed, 'line': line, 'open_checkin': open});
        // this second against the baseline: alpha up once the change starts, the rest steady
        final up = line.contains('higher');
        final f = example('features');
        link.messages.add({
          ...f,
          't': 1700000000.0 + elapsed,
          'values': {...f['values'] as Map, 'alpha_share': up ? .29 : .19, 'alpha_above': up ? .36 : .18, 'blinks_per_min': 11.0},
          'z': {...f['z'] as Map, 'alpha_above': up ? 2.3 + .2 * (cam.frame ~/ fps % 3) / 3 : .3, 'blinks_per_min': -.4},
          'words': {...f['words'] as Map, 'alpha_above': up ? 'higher' : 'usual', 'blinks_per_min': 'usual'},
        });
      }
    };
    link.messages.add(example('hello'));
    await tester.pump();
    await tester.pump();

    cam.scene('At your desk', 'A slim strip sits at the top of the screen while you work.');
    await cam.hold(3.5);

    cam.scene('It notices', 'When your signal moves away from your own usual, it asks. It never tells you what you feel.');
    line = 'alpha higher than your last half hour';
    final checkin = {
      ...example('checkin'),
      'source': 'shift',
      'prompt': "Alpha has been higher than your last half hour for the last 15 seconds. What's going on?",
    };
    open = checkin['id'] as int;
    link.messages.add(checkin);
    await cam.hold(5);

    cam.scene('You answer', 'Your answer is what counts. It is kept with that moment of your signal.');
    await cam.tap(find.text('daydreaming'));
    open = null;
    link.messages.add({'v': 1, 'type': 'checkin_closed', 'id': checkin['id']});
    await cam.hold(2);

    cam.scene('Talk it through', 'Ask the chat. A model on this computer answers from your numbers.');
    await cam.tap(find.text('chat'));
    await cam.hold(1);
    await cam.type(key('ask'), 'What changed just now?');
    await cam.tap(key('ask-send'));
    await cam.hold(1.2);
    link.messages.add({...example('chat'), 'text': replyWhat, 'source': 'model', 't': 1700000030.0});
    await cam.hold(9);

    cam.scene('Talk it through', 'It says what the signal did and asks. Words about you come from you.');
    await cam.type(key('ask'), 'I was staring out the window, thinking about the weekend.');
    await cam.tap(key('ask-send'));
    await cam.hold(1.2);
    link.messages.add({...example('chat'), 'text': replyThanks, 'source': 'model', 't': 1700000045.0});
    await cam.hold(6);
    cam.end();

    c.dispose();
    await link.messages.close();
    await tester.pump();
  }, timeout: const Timeout(Duration(minutes: 60)));

  // The window in two parts, so each renders in a few minutes; the stream goes on in both.
  testWidgets('demo film: the window, part 1', skip: skip, (tester) async {
    final w = await Window.open(tester, 'build/film/window1');
    final cam = w.cam;

    cam.scene('Live', 'Your brain rhythms as they happen, each against your own usual range.');
    await cam.hold(6);
    cam.scene('Live', "If a reading doesn't match how you feel, say so. That is kept too.");
    await cam.tap(find.text("Doesn't match how I feel"));
    await cam.hold(3);

    cam.scene('Brain map', "Each sensor's rhythm on your head. Grey is your usual; colour is the change.");
    await cam.tap(key('tab-Map'));
    await cam.hold(6);

    cam.scene('Behind the ears', 'The ear sensors count too, in the seconds they read clean.');
    await cam.tap(key('tab-Behind the ears'));
    await cam.hold(5);

    cam.scene('Signals', 'The raw signal, your heart and blood oxygen (Experimental), live.');
    await cam.tap(key('tab-Signals'));
    await cam.hold(6);

    cam.scene('All data', 'Every measure the headband gives, each against your usual.');
    await cam.tap(key('tab-All data'));
    await cam.hold(2);
    for (var i = 0; i < 4 * fps; i++) {
      await tester.drag(key('all-data'), const Offset(0, -12));
      await cam.shot();
    }
    await cam.hold(1);
    cam.end();
  }, timeout: const Timeout(Duration(minutes: 60)));

  testWidgets('demo film: the window, part 2', skip: skip, (tester) async {
    final w = await Window.open(tester, 'build/film/window2');
    final cam = w.cam;

    cam.scene('Write a note', 'Press n any time. The note is kept with this moment of your signal.');
    await cam.hold(1);
    await cam.tap(key('write-note'));
    await cam.hold(.5);
    await cam.type(key('note-field'), 'Reading the report, finally focused.');
    await cam.hold(.8);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await cam.hold(2.5);

    cam.scene('Fit', 'Where each sensor sits, and what to fix. Here the right ear sensor settles in.');
    w.contact = const {'AF7': 'good', 'AF8': 'good', 'TP9': 'good', 'TP10': 'noisy'};
    await cam.tap(key('tab-Fit'));
    await cam.hold(3);
    w.contact = const {'AF7': 'good', 'AF8': 'good', 'TP9': 'good', 'TP10': 'settling'};
    await cam.hold(2);
    w.contact = const {'AF7': 'good', 'AF8': 'good', 'TP9': 'good', 'TP10': 'good'};
    await cam.hold(2);
    cam.scene('Check the signal', 'Three short checks that what you see is really your signal.');
    await cam.tap(key('tab-Check the signal'));
    await cam.hold(4);

    cam.scene('Your day', 'Your notes and answers beside what your signal did around them.');
    await cam.tap(key('tab-Look back'));
    await cam.hold(3);
    await cam.tap(key('note-flag-1'));
    await cam.hold(4);

    cam.scene('Learn', 'What each rhythm is, what moves it, and how far to trust it.');
    await cam.tap(key('tab-Learn'));
    await cam.hold(5);

    cam.scene('Private', 'The chat model and everything else stay on this computer, encrypted.');
    await cam.tap(key('settings'));
    await cam.hold(5);
    cam.end();
  }, timeout: const Timeout(Duration(minutes: 60)));
}

/// The monitor window with the simulated stream playing into it by film time: a second each
/// second, raw in quarter seconds, as `serve` sends them.
class Window {
  Window._(this.cam);
  final Camera cam;
  var contact = const {'AF7': 'good', 'AF8': 'good', 'TP9': 'good', 'TP10': 'settling'};

  static Future<Window> open(WidgetTester tester, String dir, {double scale = 1.5}) async {
    final boundary = GlobalKey();
    final rig = Rig(replayedState().copyWith(day: () => Day.of(dayOf())));
    await rig.pump(tester, boundary: boundary, today: '2023-11-14');
    final w = Window._(Camera(tester, boundary, dir, scale));
    var later = 0; // whole seconds of the stream played past `now`
    final last = <String, double>{};
    for (final m in replay()) {
      final type = m['type'] as String;
      final t = (m['t'] as num?)?.toDouble() ?? 0;
      if (t > (last[type] ?? 0)) last[type] = t;
    }
    final raws = <Map<String, dynamic>>[];
    void nextSecond() {
      later++;
      for (final m in replay(upTo: 120 + later, contact: w.contact)) {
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

    var quarters = -1;
    w.cam.everyFrame = () {
      final f = w.cam.frame;
      if (f % fps == 0) nextSecond();
      final q = f * 4 ~/ fps;
      if (q != quarters && raws.isNotEmpty) {
        quarters = q;
        rig.state.value = reduceMonitor(rig.state.value, raws.removeAt(0));
      }
    };
    await w.cam.images();
    return w;
  }
}
