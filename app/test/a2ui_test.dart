// 034: the strip draws A2UI v1.0 cards natively and sends their buttons back as actions.

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mufuse_strip/src/a2ui.dart';
import 'package:mufuse_strip/src/controller.dart';
import 'package:mufuse_strip/src/serve_file.dart';
import 'package:mufuse_strip/src/strip_state.dart';
import 'package:mufuse_strip/src/strip_view.dart';

import 'demo_film_test.dart' show FilmLink;
import 'examples.dart';
import 'fonts.dart';

void main() {
  setUpAll(loadFonts);

  test('a card is kept by its surface id, changed by updateDataModel, gone on deleteSurface', () {
    var cards = reduceA2ui(const {}, example('a2ui')['message'] as Map<String, dynamic>);
    final card = cards['card-1']!;
    expect(card.components['root']!['component'], 'Card');
    expect(resolveValue({'@path': '/keep'}, card.data), 'Keep as a note');
    cards = reduceA2ui(cards, {
      'version': '1.0',
      'updateDataModel': {'surfaceId': 'card-1', 'path': '/keep', 'value': 'Kept'},
    });
    expect(resolveValue({'@path': '/keep'}, cards['card-1']!.data), 'Kept');
    cards = reduceA2ui(cards, {
      'version': '1.0',
      'deleteSurface': {'surfaceId': 'card-1'},
    });
    expect(cards, isEmpty);
  });

  test('another version, or a surface it does not know, changes nothing', () {
    final cards = reduceA2ui(const {}, example('a2ui')['message'] as Map<String, dynamic>);
    expect(
      reduceA2ui(cards, {
        'version': '0.9',
        'deleteSurface': {'surfaceId': 'card-1'},
      }),
      cards,
    );
    expect(
      reduceA2ui(cards, {
        'version': '1.0',
        'updateDataModel': {'surfaceId': 'card-9', 'path': '/x', 'value': 1},
      }),
      cards,
    );
  });

  test('the strip keeps the card as a line of the chat, and drops it when deleted', () {
    var s = reduce(const StripState(), example('hello'));
    s = reduce(s, example('a2ui'));
    expect(s.chat.last.role, 'card');
    expect(s.cards.keys, ['card-1']);
    s = reduce(s, {
      'v': 1,
      'type': 'a2ui',
      'message': {
        'version': '1.0',
        'deleteSurface': {'surfaceId': 'card-1'},
      },
    });
    expect(s.chat.where((l) => l.role == 'card'), isEmpty);
    expect(s.cards, isEmpty);
  });

  testWidgets('drawn in the chat: values, lines, words, buttons; a button sends its action', (tester) async {
    tester.view.physicalSize = const Size(1040, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final link = FilmLink();
    final c = StripController(
      find: () async => const ServeInfo(port: 1, token: 't', version: 1),
      connect: (_) => link,
    );
    unawaited(c.run());
    await tester.pumpWidget(
      MaterialApp(
        home: ListenableBuilder(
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
            onCardAction: c.cardAction,
          ),
        ),
      ),
    );
    link.messages
      ..add(example('hello'))
      ..add({
        ...example('status'),
        'sensors': {'AF7': 'good', 'AF8': 'good'},
      })
      ..add(example('a2ui'));
    await tester.pump();
    await tester.pump();
    c.toggleChat();
    await tester.pump();
    expect(find.text('Alpha above the slope 2.0x'), findsOneWidget); // 039: the compared alpha
    expect(tester.widget<Text>(find.byKey(const Key('a2ui-word-alpha_above'))).data, 'above your usual');
    // 044: each measure is a line of its last minutes, not a bar with a dot (it read as a slider)
    final line = tester.widget<CustomPaint>(
      find.descendant(of: find.byKey(const Key('a2ui-line-alpha_above')), matching: find.byType(CustomPaint)),
    );
    final painter = line.painter! as TrendPainter;
    expect(painter.points.length, 30);
    expect(painter.points.last, 0.3);
    expect(painter.points, contains(null)); // a gap breaks the line
    expect((painter.low, painter.high), (0.12, 0.24));
    expect(painter.tone, alphaColour);
    expect(find.text('What I looked at · last 5 min · against your usual range'), findsOneWidget);
    await tester.tap(find.text('Keep as a note'));
    await tester.pump();
    final sent = link.sent.last;
    expect(sent['type'], 'a2ui_action');
    final action = sent['action']! as Map;
    expect(action['name'], 'keep');
    expect(action['surfaceId'], 'card-1');
    expect(action['sourceComponentId'], 'keep');
    expect((action['context'] as Map)['summary'], contains('Alpha above the slope 2.0x'));
    expect(action['timestamp'], isA<String>());
    expect(tester.takeException(), isNull);
    c.dispose();
    await link.messages.close();
    await tester.pump();
  });
}
