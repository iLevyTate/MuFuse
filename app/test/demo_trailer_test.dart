// The trailer's close-ups (031): the window with the simulated stream playing into it, drawn at
// 2.5x so a part of it can fill the screen sharply. Frames into build/trailer/live/ and
// build/trailer/more/. Runs only when asked, one part at a time (each takes a few minutes):
//
//   MUFUSE_TRAILER=1 flutter test test/demo_trailer_test.dart --plain-name "part 1"
//   MUFUSE_TRAILER=1 flutter test test/demo_trailer_test.dart --plain-name "part 2"
//   uv run --with pillow python scripts/demo/make_trailer.py OUT.mp4

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'demo_film_test.dart' show Window, key;
import 'fonts.dart';

const scale = 2.5;

void main() {
  setUpAll(loadFonts);
  final skip = !Platform.environment.containsKey('MUFUSE_TRAILER');

  testWidgets('trailer part 1: live overview and the map', skip: skip, (tester) async {
    final w = await Window.open(tester, 'build/trailer/live', scale: scale);
    final cam = w.cam;
    cam.scene('overview', '');
    await cam.hold(7);
    cam.scene('map', '');
    await cam.tap(key('tab-Map'));
    await cam.hold(5);
    cam.end();
  }, timeout: const Timeout(Duration(minutes: 60)));

  testWidgets('trailer part 2: signals, fit and the day', skip: skip, (tester) async {
    final w = await Window.open(tester, 'build/trailer/more', scale: scale);
    final cam = w.cam;
    cam.scene('signals', '');
    await cam.tap(key('tab-Signals'));
    await cam.hold(4);
    cam.scene('fit', '');
    w.contact = const {'AF7': 'good', 'AF8': 'good', 'TP9': 'good', 'TP10': 'noisy'};
    await cam.tap(key('tab-Fit'));
    await cam.hold(1.5);
    w.contact = const {'AF7': 'good', 'AF8': 'good', 'TP9': 'good', 'TP10': 'settling'};
    await cam.hold(1.5);
    w.contact = const {'AF7': 'good', 'AF8': 'good', 'TP9': 'good', 'TP10': 'good'};
    await cam.hold(1.5);
    cam.scene('day', '');
    await cam.tap(key('tab-Look back'));
    await cam.hold(.5);
    await cam.tap(key('note-flag-1'));
    await cam.hold(3);
    cam.end();
  }, timeout: const Timeout(Duration(minutes: 60)));
}
