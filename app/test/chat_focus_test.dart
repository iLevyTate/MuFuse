// 032: opening the chat puts the cursor in its box, so typing goes straight in.

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mufuse_strip/src/controller.dart';
import 'package:mufuse_strip/src/serve_file.dart';
import 'package:mufuse_strip/src/strip_view.dart';

import 'demo_film_test.dart' show FilmLink;
import 'examples.dart';

void main() {
  testWidgets('the ask box has the focus as soon as the chat opens', (tester) async {
    tester.view.physicalSize = const Size(1040, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final link = FilmLink();
    final c = StripController(find: () async => const ServeInfo(port: 1, token: 't', version: 1), connect: (_) => link);
    unawaited(c.run());
    await tester.pumpWidget(MaterialApp(
      home: ListenableBuilder(
        listenable: c,
        builder: (_, _) => StripView(state: c.state, engineRunning: c.engineRunning, onCheckIn: c.checkIn, onMark: c.mark, onSnooze: c.snooze, onAnswer: c.answer, chatOpen: c.chatOpen, onChat: c.toggleChat, onAsk: c.ask),
      ),
    ));
    link.messages
      ..add(example('hello'))
      ..add({...example('status'), 'sensors': {'AF7': 'good', 'AF8': 'good'}});
    await tester.pump();
    await tester.pump();
    await tester.tap(find.text('chat'));
    await tester.pump();
    await tester.pump();
    final field = tester.widget<EditableText>(find.descendant(of: find.byKey(const Key('ask')), matching: find.byType(EditableText)));
    expect(field.focusNode.hasFocus, isTrue);
    c.dispose();
    await link.messages.close();
    await tester.pump();
  });
}
