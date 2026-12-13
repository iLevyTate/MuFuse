// 033: the strip can shrink to a small floating pill (the mark, the signal dot, the clock) that
// is dragged anywhere and clicked to open again; a new check-in opens it so nothing is missed.

import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mufuse_strip/src/controller.dart';
import 'package:mufuse_strip/src/mini_view.dart';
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

  late _Views views;
  setUp(() => views = _Views());

  Future<(StripController, FilmLink)> open(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1040, 600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final link = FilmLink();
    final c = StripController(find: () async => const ServeInfo(port: 1, token: 't', version: 1), connect: (_) => link, views: views);
    unawaited(c.run());
    await tester.pumpWidget(MaterialApp(
      home: ListenableBuilder(
        listenable: c,
        builder: (_, _) => WindowFit(
          mini: c.mini,
          miniView: c.miniView,
          child: StripView(
            state: c.state,
            engineRunning: c.engineRunning,
            onCheckIn: c.checkIn,
            onMark: c.mark,
            onSnooze: c.toggleSnooze,
            onAnswer: c.answer,
            chatOpen: c.chatOpen,
            onChat: c.toggleChat,
            onAsk: c.ask,
            mini: c.mini,
            onMini: c.toggleMini,
            miniView: c.miniView,
            onMiniView: c.setMiniView,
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

  // 040: the pill shows the clock, the activity line or both, as chosen; the choice is kept
  testWidgets('right-click steps through what the pill shows: the line, both, the time; the window follows', (tester) async {
    // 043: a menu opened inside the pill's own small window and was clipped to a sliver
    final (c, link) = await open(tester);
    await tester.tap(find.byKey(const Key('make-small')));
    await tester.pump();
    await tester.pump();
    expect(find.byKey(const Key('mini-line')), findsNothing);
    Future<void> rightClick() async {
      await tester.tapAt(tester.getCenter(find.byKey(const Key('mini-strip'))), buttons: kSecondaryButton);
      await tester.pump();
      await tester.pump();
    }

    await rightClick();
    expect(find.byKey(const Key('mini-line')), findsOneWidget);
    expect(find.byKey(const Key('mini-time')), findsNothing);
    expect(views.saved, [MiniView.line]);
    expect(asked.last, ('mini', miniWidthFor(MiniView.line)));
    await rightClick();
    expect(find.byKey(const Key('mini-line')), findsOneWidget);
    expect(find.byKey(const Key('mini-time')), findsOneWidget);
    expect(asked.last, ('mini', miniWidthFor(MiniView.both)));
    await rightClick();
    expect(find.byKey(const Key('mini-line')), findsNothing);
    expect(views.saved, [MiniView.line, MiniView.both, MiniView.time]);
    expect(find.byType(PopupMenuItem<MiniView>), findsNothing); // no menu to clip
    await close(tester, c, link);
  });

  testWidgets('the kept choice is what a new strip starts with', (tester) async {
    views.kept = MiniView.both;
    final (c, link) = await open(tester);
    expect(c.miniView, MiniView.both);
    await close(tester, c, link);
  });

  // 040: the moon button was dead while snoozed; it now resumes, and says until when
  testWidgets('snoozed, the strip says until when, and the moon button resumes check-ins', (tester) async {
    final (c, link) = await open(tester);
    final until = DateTime(2026, 12, 2, 15, 40).millisecondsSinceEpoch / 1000;
    link.messages.add({...example('status'), 'snoozed': true, 'snoozed_until': until});
    await tester.pump();
    await tester.pump();
    expect(find.text('snoozed till 15:40'), findsOneWidget);
    await tester.tap(find.byKey(const Key('snooze')));
    await tester.pump();
    expect(link.sent.last, {'type': 'unsnooze'});
    link.messages.add({...example('status'), 'snoozed': false, 'snoozed_until': null});
    await tester.pump();
    await tester.pump();
    expect(find.textContaining('snoozed'), findsNothing);
    await tester.tap(find.byKey(const Key('snooze')));
    await tester.pump();
    expect(link.sent.last, {'type': 'snooze'});
    await close(tester, c, link);
  });
}

class _Views implements MiniViewStore {
  MiniView kept = MiniView.time;
  final saved = <MiniView>[];
  @override
  MiniView load() => kept;
  @override
  void save(MiniView view) => saved.add(view);
}
