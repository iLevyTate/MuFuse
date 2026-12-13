import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mufuse_strip/src/controller.dart';
import 'package:mufuse_strip/src/serve_file.dart';
import 'package:mufuse_strip/src/strip_state.dart';
import 'package:mufuse_strip/src/strip_view.dart';

import 'examples.dart';
import 'fonts.dart';

/// A replayed engine: messages are handed over one by one, commands are recorded.
class FakeLink implements EngineLink {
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

/// An engine that confirms a cloud switch the way `mufuse serve` does.
class CloudLink extends FakeLink {
  @override
  Future<Map<String, dynamic>> command(Map<String, Object?> body) async {
    sent.add(body);
    return {'v': 1, 'type': 'ok', if (body['type'] == 'cloud') 'cloud': body['on']};
  }
}

/// An engine that confirms the tone switch the way `mufuse serve` does.
class ToneLink extends FakeLink {
  @override
  Future<Map<String, dynamic>> command(Map<String, Object?> body) async {
    sent.add(body);
    return {'v': 1, 'type': 'ok', if (body['type'] == 'tone') 'tone': body['on']};
  }
}

Widget host(StripController c) => MaterialApp(
      home: Scaffold(
        body: ListenableBuilder(
          listenable: c,
          builder: (_, _) => StripView(
            state: c.state,
            engineRunning: c.engineRunning,
            error: c.lastError,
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
    );

void main() {
  setUpAll(loadFonts);

  testWidgets('without an engine it says how to start one', (tester) async {
    final c = StripController(find: () async => null, retry: const Duration(milliseconds: 10));
    unawaited(c.run());
    await tester.pumpWidget(host(c));
    await tester.pump(const Duration(milliseconds: 20));
    expect(find.text('Engine not running'), findsOneWidget);
    expect(find.text(startCommand), findsOneWidget);
    c.dispose();
    await tester.pump(const Duration(milliseconds: 20));
  });

  testWidgets('the chat panel shows replies as sent, badges cloud ones, asks and switches cloud', (tester) async {
    final link = CloudLink();
    final c = StripController(
      find: () async => const ServeInfo(port: 1, token: 't', version: 1),
      connect: (_) => link,
    );
    unawaited(c.run());
    await tester.pumpWidget(host(c));
    link.messages
      ..add(example('hello'))
      ..add({...example('status'), 'sensors': {'AF7': 'good', 'AF8': 'good'}});
    await tester.pump();
    await tester.pump();
    expect(find.byKey(const Key('chat')), findsNothing);
    await tester.tap(find.text('chat'));
    await tester.pump();
    expect(find.byKey(const Key('chat')), findsOneWidget);

    final said = example('chat');
    link.messages
      ..add(said)
      ..add({...said, 'text': 'From the cloud model, as sent.', 'cloud': true, 'source': 'model'});
    await tester.pump();
    await tester.pump();
    expect(find.text(said['text'] as String), findsOneWidget);
    expect(find.text('From the cloud model, as sent.'), findsOneWidget);
    expect(find.byKey(const Key('cloud-badge')), findsOneWidget); // only the cloud line

    await tester.enterText(find.byKey(const Key('ask')), 'what are you seeing?');
    await tester.tap(find.byKey(const Key('ask-send')));
    await tester.pump();
    expect(link.sent.last, {'type': 'ask', 'text': 'what are you seeing?'});
    expect(find.text('what are you seeing?'), findsOneWidget); // the wearer's own line

    await tester.tap(find.byKey(const Key('cloud-switch')));
    await tester.pump();
    await tester.pump();
    expect(link.sent.last, {'type': 'cloud', 'on': true});
    expect(tester.widget<Switch>(find.byKey(const Key('cloud-switch'))).value, isTrue);
    c.dispose();
    await link.messages.close();
    await tester.pump();
  });

  testWidgets('the open chat fits the strip window, its ask field in sight', (tester) async {
    // The client area of the 840 x 290 window the Windows runner opens (title bar and frame off).
    await tester.binding.setSurfaceSize(const Size(824, 251));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final link = FakeLink();
    final c = StripController(
      find: () async => const ServeInfo(port: 1, token: 't', version: 1),
      connect: (_) => link,
    );
    unawaited(c.run());
    await tester.pumpWidget(host(c));
    link.messages
      ..add(example('hello'))
      ..add({...example('status'), 'sensors': {'AF7': 'good', 'AF8': 'good'}});
    await tester.pump();
    await tester.pump();
    await tester.tap(find.text('chat'));
    await tester.pump();
    expect(tester.takeException(), isNull); // no "bottom overflowed"
    expect(tester.getRect(find.byKey(const Key('ask'))).bottom, lessThanOrEqualTo(251));
    c.dispose();
    await link.messages.close();
    await tester.pump();
  });

  testWidgets('a shift check-in shows its prompt above the question, with the tone switch', (tester) async {
    final link = ToneLink();
    final c = StripController(
      find: () async => const ServeInfo(port: 1, token: 't', version: 1),
      connect: (_) => link,
    );
    unawaited(c.run());
    await tester.pumpWidget(host(c));
    const prompt = "Alpha has been higher than your last half hour for the last 15 seconds. What's going on?";
    link.messages
      ..add(example('hello'))
      ..add({...example('status'), 'sensors': {'AF7': 'good', 'AF8': 'good'}})
      ..add({...example('checkin'), 'source': 'shift', 'prompt': prompt});
    await tester.pump();
    await tester.pump();
    expect(find.text(prompt), findsOneWidget);
    final question = example('checkin')['question'] as String;
    expect(tester.getRect(find.text(prompt)).bottom, lessThanOrEqualTo(tester.getRect(find.text(question)).top));
    expect(find.byType(OutlinedButton), findsNWidgets((example('checkin')['answers'] as List).length)); // the answers as before
    final tone = find.byKey(const Key('tone-switch'));
    expect(tester.widget<IconButton>(tone).isSelected, isTrue); // from hello
    expect(tester.widget<IconButton>(tone).tooltip, 'Sound with change prompts'); // ux pass St1
    await tester.tap(tone);
    await tester.pump();
    await tester.pump();
    expect(link.sent.last, {'type': 'tone', 'on': false});
    expect(tester.widget<IconButton>(tone).isSelected, isFalse);
    expect(tester.takeException(), isNull);

    link.messages.add({...example('checkin'), 'id': 2}); // a random one: no prompt, no switch
    await tester.pump();
    await tester.pump();
    expect(find.text(prompt), findsNothing);
    expect(find.byKey(const Key('tone-switch')), findsNothing);
    c.dispose();
    await link.messages.close();
    await tester.pump();
  });

  testWidgets('St2: "Not now" on a change prompt snoozes check-ins and closes the panel', (tester) async {
    final link = FakeLink();
    final c = StripController(find: () async => const ServeInfo(port: 1, token: 't', version: 1), connect: (_) => link);
    unawaited(c.run());
    await tester.pumpWidget(host(c));
    link.messages
      ..add(example('hello'))
      ..add({...example('status'), 'sensors': {'AF7': 'good', 'AF8': 'good'}})
      ..add({...example('checkin'), 'source': 'shift', 'prompt': 'Alpha has been higher than your last half hour.'});
    await tester.pump();
    await tester.pump();
    expect(find.byKey(const Key('checkin')), findsOneWidget);
    await tester.tap(find.byKey(const Key('not-now')));
    await tester.pump();
    await tester.pump();
    expect(link.sent.last, {'type': 'snooze'});
    expect(find.byKey(const Key('checkin')), findsNothing);
    link.messages.add({...example('status'), 'open_checkin': example('checkin')['id']}); // the engine lets it run out
    await tester.pump();
    expect(find.byKey(const Key('checkin')), findsNothing);
    expect(tester.takeException(), isNull);
    c.dispose();
    await link.messages.close();
    await tester.pump();
  });

  testWidgets('a random check-in has no "Not now": the bar keeps its snooze', (tester) async {
    final link = FakeLink();
    final c = StripController(find: () async => const ServeInfo(port: 1, token: 't', version: 1), connect: (_) => link);
    unawaited(c.run());
    await tester.pumpWidget(host(c));
    link.messages
      ..add(example('hello'))
      ..add(example('checkin'));
    await tester.pump();
    await tester.pump();
    expect(find.byKey(const Key('checkin')), findsOneWidget);
    expect(find.byKey(const Key('not-now')), findsNothing);
    c.dispose();
    await link.messages.close();
    await tester.pump();
  });

  testWidgets('a replayed session drives the strip and the check-in panel', (tester) async {
    final link = FakeLink();
    final c = StripController(
      find: () async => const ServeInfo(port: 1, token: 't', version: 1),
      connect: (_) => link,
    );
    unawaited(c.run());
    await tester.pumpWidget(host(c));
    link.messages
      ..add(example('hello'))
      ..add({
        ...example('status'),
        'sensors': {'AF7': 'good', 'AF8': 'none'},
        'line': 'fix AF8 first: no readings',
        'elapsed': 61.0,
      });
    await tester.pump();
    await tester.pump();
    expect(find.text('fix AF8'), findsOneWidget);
    expect(find.text('01:01'), findsOneWidget);
    expect(find.text('fix AF8 first: no readings'), findsOneWidget);
    final dot = tester.widget<Container>(find.byKey(const Key('dot')));
    expect((dot.decoration! as BoxDecoration).color, fairAmber);

    await tester.tap(find.text('mark'));
    await tester.tap(find.byTooltip('snooze check-ins for an hour'));
    await tester.pump();
    expect(link.sent.map((m) => m['type']), ['mark', 'snooze']);
    expect(c.state.moments.where((m) => m.kind == MomentKind.mark), hasLength(1)); // on the horizon

    final asked = example('checkin');
    final answers = asked['answers'] as List;
    link.messages.add(asked);
    await tester.pump();
    await tester.pump();
    expect(find.byKey(const Key('checkin')), findsOneWidget);
    final shown = tester.widgetList<OutlinedButton>(find.byType(OutlinedButton)).map((b) => (b.child! as Text).data);
    expect(shown, answers);

    await tester.tap(find.byKey(Key('answer:${answers.first}')));
    await tester.pump();
    expect(link.sent.last, {'type': 'answer', 'id': asked['id'], 'answer': answers.first, 'text': null});

    await tester.tap(find.byKey(const Key('answer:own words')));
    await tester.pump();
    await tester.enterText(find.byKey(const Key('words')), 'the meeting at three');
    await tester.tap(find.byKey(const Key('send')));
    await tester.pump();
    expect(link.sent.last, {'type': 'answer', 'id': asked['id'], 'answer': 'own words', 'text': 'the meeting at three'});

    link.messages.add({...example('checkin_closed'), 'id': asked['id']});
    await tester.pump();
    await tester.pump();
    expect(find.byKey(const Key('checkin')), findsNothing);
    c.dispose();
    await link.messages.close();
    await tester.pump();
  });
}
