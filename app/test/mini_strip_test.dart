// 033: the strip can shrink to a small floating pill (the mark, the signal dot, the clock) that
// is dragged anywhere and clicked to open again; a new check-in opens it so nothing is missed.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mufuse_strip/src/controller.dart';
import 'package:mufuse_strip/src/serve_file.dart';
import 'package:mufuse_strip/src/strip_view.dart';
import 'package:mufuse_strip/src/window_fit.dart';

import 'demo_film_test.dart' show FilmLink;
import 'examples.dart';

void main() {
  final asked = <(String, Object?)>[];
  setUp(() {
    asked.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(windowChannel, (call) async {
      asked.add((call.method, call.arguments));
      return null;
    });
  });
  tearDown(() => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(windowChannel, null));

  Future<(StripController, FilmLink)> open(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1040, 600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final link = FilmLink();
    final c = StripController(find: () async => const ServeInfo(port: 1, token: 't', version: 1), connect: (_) => link);
    unawaited(c.run());
    await tester.pumpWidget(MaterialApp(
      home: ListenableBuilder(
        listenable: c,
        builder: (_, _) => WindowFit(
          mini: c.mini,
          child: StripView(
            state: c.state,
            engineRunning: c.engineRunning,
            onCheckIn: c.checkIn,
            onMark: c.mark,
            onSnooze: c.snooze,
            onAnswer: c.answer,
            chatOpen: c.chatOpen,
            onChat: c.toggleChat,
            onAsk: c.ask,
            mini: c.mini,
            onMini: c.toggleMini,
          ),
        ),
      ),
    ));
    link.messages
      ..add(example('hello'))
      ..add({...example('status'), 'sensors': {'AF7': 'good', 'AF8': 'good'}, 'elapsed': 125.0});
    await tester.pump();
    await tester.pump();
    return (c, link);
  }

  Future<void> close(WidgetTester tester, StripController c, FilmLink link) async {
    c.dispose();
    await link.messages.close();
    await tester.pump();
  }

  testWidgets('"make small" shrinks the strip to the mark, the dot and the clock; a click opens it', (tester) async {
    final (c, link) = await open(tester);
    await tester.tap(find.byKey(const Key('make-small')));
    await tester.pump();
    await tester.pump();
    expect(c.mini, isTrue);
    expect(find.byKey(const Key('mini-strip')), findsOneWidget);
    expect(find.text('check in'), findsNothing);
    expect(find.text('02:05'), findsOneWidget);
    expect(asked.map((a) => a.$1), contains('mini'));
    expect(asked.firstWhere((a) => a.$1 == 'mini').$2, isA<double>());

    await tester.tap(find.byKey(const Key('mini-strip')));
    await tester.pump();
    await tester.pump();
    expect(c.mini, isFalse);
    expect(find.text('check in'), findsOneWidget);
    expect(asked.map((a) => a.$1), contains('unmini'));
    await close(tester, c, link);
  });

  testWidgets('shrinking closes the chat; a new check-in opens the strip again', (tester) async {
    final (c, link) = await open(tester);
    c.toggleChat();
    c.toggleMini();
    expect(c.chatOpen, isFalse);
    link.messages.add({...example('checkin')});
    await tester.pump();
    await tester.pump();
    expect(c.mini, isFalse);
    expect(find.text("What's on your mind?"), findsOneWidget);
    await close(tester, c, link);
  });

  testWidgets('dragging the pill moves the window', (tester) async {
    final (c, link) = await open(tester);
    c.toggleMini();
    await tester.pump();
    await tester.pump();
    await tester.drag(find.byKey(const Key('mini-strip')), const Offset(80, 30));
    await tester.pump();
    expect(asked.map((a) => a.$1), contains('startDrag'));
    expect(c.mini, isTrue);
    await close(tester, c, link);
  });
}
