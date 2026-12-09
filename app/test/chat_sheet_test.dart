import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mufuse_strip/src/chat_sheet.dart';
import 'package:mufuse_strip/src/strip_state.dart';
import 'package:mufuse_strip/src/theme.dart';

import 'examples.dart';
import 'fonts.dart';

Future<void> pumpSheet(WidgetTester tester, StripState state) => tester.pumpWidget(MaterialApp(
      theme: stripTheme(),
      home: Material(
        color: canvas,
        child: Align(
          alignment: Alignment.topCenter,
          child: SizedBox(width: 824, child: ChatSheet(state: state, onAsk: (_) {}, onCloud: (_) {})),
        ),
      ),
    ));

void main() {
  setUpAll(loadFonts);

  testWidgets('an insight shows its text as sent, with its title and tier as a tag', (tester) async {
    final insight = example('insight');
    await pumpSheet(tester, reduce(const StripState(), insight));
    expect(find.text(insight['text'] as String), findsOneWidget);
    expect(find.text('Attention drift · speculative'), findsOneWidget);
    expect(find.byKey(const Key('cloud-badge')), findsNothing);
  });

  testWidgets('the ask field says where answers come from', (tester) async {
    await pumpSheet(tester, const StripState());
    expect(find.text('local · this PC'), findsOneWidget);
    await pumpSheet(tester, const StripState(cloud: true));
    expect(find.text('cloud model'), findsOneWidget);
  });

  testWidgets('with room the now-card is pinned above the lines', (tester) async {
    await pumpSheet(tester, const StripState(chat: [ChatLine(role: 'you', text: 'hello')]));
    final card = tester.getRect(find.byKey(const Key('now-card')));
    final line = tester.getRect(find.text('hello'));
    expect(card.bottom, lessThan(line.top));
    expect(tester.takeException(), isNull);
  });

  // 038: a way in, and a sign that an answer is coming
  testWidgets('before anything is asked, three starters ask with one tap', (tester) async {
    final asked = <String>[];
    await tester.pumpWidget(MaterialApp(
      theme: stripTheme(),
      home: Material(child: SizedBox(width: 824, child: ChatSheet(state: const StripState(), onAsk: asked.add, onCloud: (_) {}))),
    ));
    await tester.tap(find.byKey(const Key('starter-1')));
    expect(asked, ['What has changed since I started?']);
    await pumpSheet(tester, const StripState().withLine(const ChatLine(role: 'you', text: 'hi')));
    expect(find.byKey(const Key('starter-0')), findsNothing);
  });

  testWidgets('while the answer is on its way the chat says so, and not after', (tester) async {
    final asked = const StripState().withLine(const ChatLine(role: 'you', text: 'what changed?'));
    await pumpSheet(tester, asked);
    expect(find.byKey(const Key('thinking')), findsOneWidget);
    await pumpSheet(tester, asked.withLine(const ChatLine(role: 'assistant', text: 'Alpha is 9% now.')));
    expect(find.byKey(const Key('thinking')), findsNothing);
  });
}
