// 020: the headband renders with live sensor marks on top, every view, written to
// build/screens/render-<view>.png for a look.

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mufuse_strip/src/monitor_head.dart';
import 'package:mufuse_strip/src/monitor_renders.dart';
import 'package:mufuse_strip/src/strip_view.dart';
import 'package:mufuse_strip/src/theme.dart';

import 'fonts.dart';

const _contact = {'AF7': 'good', 'AF8': 'noisy', 'TP9': 'good', 'TP10': 'settling'};

Future<void> _shoot(WidgetTester tester, HeadView view, {bool hearing = false}) async {
  tester.view.physicalSize = const Size(640, 560);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final boundary = GlobalKey();
  final spec = renderSpecs[view]!;
  await tester.pumpWidget(MaterialApp(
    theme: stripTheme(),
    home: RepaintBoundary(
      key: boundary,
      child: ColoredBox(
        color: canvasDeep,
        child: HeadRender(view: view, marks: SensorMark.all((s) => _contact[s]), hearing: hearing, lit: true),
      ),
    ),
  ));
  await tester.runAsync(() => precacheImage(AssetImage(spec.asset), tester.element(find.byType(HeadRender))));
  await tester.pumpAndSettle();
  expect(tester.takeException(), isNull);
  await tester.runAsync(() async {
    final render = boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await render.toImage();
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    File('build/screens/render-${view.name}${hearing ? '-hearing' : ''}.png')
      ..createSync(recursive: true)
      ..writeAsBytesSync(png!.buffer.asUint8List());
  });
}

void main() {
  setUpAll(loadFonts);

  test('every view names only sensors it can see, inside the picture', () {
    for (final spec in renderSpecs.values) {
      expect(spec.sensors, isNotEmpty);
      for (final f in spec.sensors.values) {
        expect(f.dx, inInclusiveRange(0.1, 0.9));
        expect(f.dy, inInclusiveRange(0.1, 0.9));
      }
    }
    expect(renderSpecs[HeadView.top]!.sensors.keys, containsAll(['AF7', 'AF8', 'TP9', 'TP10']));
    expect(renderSpecs[HeadView.front]!.sensors.keys.toSet(), {'AF7', 'AF8'});
    expect(renderSpecs[HeadView.back]!.sensors.keys.toSet(), {'TP9', 'TP10'});
  });

  for (final view in HeadView.values) {
    testWidgets('the ${view.name} render with its sensors', (t) => _shoot(t, view));
  }
  testWidgets('from above with what each sensor hears', (t) => _shoot(t, HeadView.top, hearing: true));

  testWidgets('the view switch changes the view', (tester) async {
    var shown = HeadView.top;
    await tester.pumpWidget(MaterialApp(
      theme: stripTheme(),
      home: Scaffold(body: StatefulBuilder(builder: (_, set) => HeadViewSwitch(view: shown, onView: (v) => set(() => shown = v)))),
    ));
    await tester.tap(find.byKey(const Key('view-back')));
    await tester.pump();
    expect(shown, HeadView.back);
  });
}
