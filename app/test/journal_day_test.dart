// The journal and the Day (019 part b): a note one key away on the strip and in the monitor window,
// saved with Enter, cancelled with Esc, the crisis reply shown in full when the words call for it;
// and Look back opening on the whole day, its notes opening onto the signal around them.

import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mufuse_strip/src/controller.dart';
import 'package:mufuse_strip/src/journal.dart';
import 'package:mufuse_strip/src/monitor_charts.dart';
import 'package:mufuse_strip/src/monitor_parts.dart';
import 'package:mufuse_strip/src/monitor_state.dart';
import 'package:mufuse_strip/src/serve_file.dart';
import 'package:mufuse_strip/src/strip_view.dart';

import 'examples.dart';
import 'fonts.dart';
import 'monitor_fixture.dart';
import 'monitor_rig.dart';

/// The fixed crisis reply as the engine sends it (src/mufuse/chat/crisis.py), shortened.
const crisisReply = "It sounds like things are very hard right now, and I'm glad you said it. MuFuse can't help "
    'with this, but people can, right now:\n- In the United States: call or text 988 (Suicide & Crisis Lifeline), any time.';

/// An engine for the strip that keeps notes the way `mufuse serve` does.
class NoteLink implements EngineLink {
  final messages = StreamController<Map<String, dynamic>>();
  final sent = <Map<String, Object?>>[];
  String? crisis;

  @override
  Stream<Map<String, dynamic>> events() => messages.stream;

  @override
  Future<Map<String, dynamic>> command(Map<String, Object?> body) async {
    sent.add(body);
    if (body['type'] == 'journal_add' && '${body['text']}'.trim().isEmpty) return {'v': 1, 'type': 'error', 'error': 'a note needs words'};
    return {'v': 1, 'type': 'ok', 't': 1700000050.0, if (body['type'] == 'journal_add') 'crisis': crisis};
  }

  @override
  void close() {}
}

MButton button(WidgetTester tester, Key key) => tester.widget<MButton>(find.byKey(key));

Future<void> write(WidgetTester tester, String words) async {
  await tester.enterText(find.byKey(const Key('note-field')), words);
  await tester.testTextInput.receiveAction(TextInputAction.done); // Enter
  await tester.pump();
}

void main() {
  setUpAll(loadFonts);

  group('the journal in the monitor window', () {
    testWidgets('"Write a note" opens a small sheet; Enter keeps the words and tags; "Saved", then it closes', (tester) async {
      final rig = Rig(replayedState());
      await rig.pump(tester);
      expect(find.byKey(const Key('write-sheet')), findsNothing);
      await tester.tap(find.byKey(const Key('write-note')));
      await tester.pump();
      expect(find.byKey(const Key('write-sheet')), findsOneWidget);
      expect(find.text(writeHint), findsOneWidget);
      expect(find.byKey(const Key('tag:daydreaming')), findsOneWidget); // the check-in answers, from hello
      expect(find.byKey(const Key('tag:own words')), findsNothing);
      await tester.tap(find.byKey(const Key('tag:planning')));
      await tester.pump();
      await write(tester, '  Coffee, then the call.  ');
      expect(rig.asked.notes.single.$1, 'Coffee, then the call.'); // trimmed, otherwise as written
      expect(rig.asked.notes.single.$2, ['planning']);
      expect(find.byKey(const Key('note-saved')), findsOneWidget);
      await tester.pump(savedFor + const Duration(milliseconds: 100));
      expect(find.byKey(const Key('write-sheet')), findsNothing);
    });

    testWidgets('an empty note is never sent; Esc cancels', (tester) async {
      final rig = Rig(replayedState());
      await rig.pump(tester);
      await tester.tap(find.byKey(const Key('write-note')));
      await tester.pump();
      await write(tester, '   ');
      await tester.tap(find.byKey(const Key('note-save')));
      await tester.pump();
      expect(rig.asked.notes, isEmpty);
      expect(find.byKey(const Key('write-sheet')), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      expect(find.byKey(const Key('write-sheet')), findsNothing);
    });

    testWidgets('a note the engine did not keep keeps its words and says so', (tester) async {
      final rig = Rig(replayedState())..noteError = 'not connected';
      await rig.pump(tester);
      await tester.tap(find.byKey(const Key('write-note')));
      await tester.pump();
      await write(tester, 'still here');
      expect(tester.widget<Text>(find.byKey(const Key('note-hint'))).data, 'Not saved (not connected). Your words are still here.');
      expect(find.text('still here'), findsOneWidget);
    });

    testWidgets('crisis words: the fixed reply is shown in full, beside the saved note, until it is closed', (tester) async {
      final rig = Rig(replayedState())..crisis = crisisReply;
      await rig.pump(tester);
      await tester.tap(find.byKey(const Key('write-note')));
      await tester.pump();
      await write(tester, 'I can not do this any more');
      expect(find.byKey(const Key('note-saved-quiet')), findsOneWidget);
      expect(tester.widget<Text>(find.byKey(const Key('crisis'))).textSpan!.toPlainText().replaceAll('•  ', '- '), crisisReply); // the words exactly as sent
      await tester.pump(const Duration(seconds: 30)); // never dismissed on a timer
      expect(find.byKey(const Key('crisis')), findsOneWidget);
      await tester.tap(find.byKey(const Key('crisis-close')));
      await tester.pump();
      expect(find.byKey(const Key('write-sheet')), findsNothing);
    });

    testWidgets('n opens the note from any tab; not with Ctrl, and not while typing elsewhere', (tester) async {
      final rig = Rig(replayedState());
      await rig.pump(tester, tab: MonitorTab.learn);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyN);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pump();
      expect(find.byKey(const Key('write-sheet')), findsNothing);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyN);
      await tester.pump();
      expect(find.byKey(const Key('write-sheet')), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      // typing a count in Fit › Check the signal: an n there is not a note
      await tester.tap(find.byKey(const Key('tab-Fit')).first);
      await tester.pump();
      await tester.tap(find.byKey(const Key('tab-Check the signal')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('experiment-heart')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('guess-yes')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('try-start')));
      await tester.pump();
      for (var k = 1; k <= 31; k++) {
        await rig.second(tester, now + k);
      }
      expect(find.byKey(const Key('heart-count')), findsOneWidget);
      await tester.showKeyboard(find.byKey(const Key('heart-count')));
      await tester.sendKeyEvent(LogicalKeyboardKey.keyN);
      await tester.pump();
      expect(find.byKey(const Key('write-sheet')), findsNothing);
    });
  });

  group('the journal on the strip', () {
    late NoteLink link;
    late StripController c;

    Future<void> pumpStrip(WidgetTester tester) async {
      link = NoteLink();
      c = StripController(find: () async => const ServeInfo(port: 1, token: 't', version: 1), connect: (_) => link);
      unawaited(c.run());
      await tester.pumpWidget(MaterialApp(
        theme: stripTheme(),
        home: Scaffold(
          body: ListenableBuilder(
            listenable: c,
            builder: (_, _) => StripView(
              state: c.state,
              engineRunning: c.engineRunning,
              onCheckIn: () {},
              onMark: () async => null,
              onSnooze: () {},
              onAnswer: (_, _, _) {},
              chatOpen: c.chatOpen,
              onChat: c.toggleChat,
              writing: c.writing,
              onWrite: c.toggleWrite,
              onSaveNote: c.writeNote,
            ),
          ),
        ),
      ));
      link.messages
        ..add(example('hello'))
        ..add({...example('status'), 'sensors': {'AF7': 'good', 'AF8': 'good'}});
      await tester.pump();
      await tester.pump();
    }

    tearDown(() => c.dispose());

    testWidgets('"write" opens a box under the bar; Enter saves with the tags; Esc cancels', (tester) async {
      await pumpStrip(tester);
      expect(find.byKey(const Key('write-panel')), findsNothing);
      await tester.tap(find.byKey(const Key('write')));
      await tester.pump();
      expect(find.byKey(const Key('write-panel')), findsOneWidget);
      await tester.tap(find.byKey(const Key('tag:on task')));
      await tester.pump();
      await write(tester, 'Back from lunch');
      expect(link.sent.last, {'type': 'journal_add', 'text': 'Back from lunch', 'tags': ['on task']});
      expect(find.byKey(const Key('note-saved')), findsOneWidget);
      await tester.pump(savedFor + const Duration(milliseconds: 100));
      expect(find.byKey(const Key('write-panel')), findsNothing);
      // again, and away with Esc
      await tester.tap(find.byKey(const Key('write')));
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      expect(find.byKey(const Key('write-panel')), findsNothing);
      expect(link.sent.where((b) => b['type'] == 'journal_add'), hasLength(1));
    });

    testWidgets('the chat and the note take turns below the bar', (tester) async {
      await pumpStrip(tester);
      await tester.tap(find.byKey(const Key('write')));
      await tester.pump();
      c.toggleChat();
      await tester.pump();
      expect(find.byKey(const Key('write-panel')), findsNothing);
      expect(find.byKey(const Key('chat')), findsOneWidget);
      c.toggleWrite();
      await tester.pump();
      expect(find.byKey(const Key('chat')), findsNothing);
    });

    testWidgets('crisis words: the reply shows in full in the strip and stays until closed', (tester) async {
      await pumpStrip(tester);
      link.crisis = crisisReply;
      await tester.tap(find.byKey(const Key('write')));
      await tester.pump();
      await write(tester, 'I want to disappear');
      expect(tester.widget<Text>(find.byKey(const Key('crisis'))).textSpan!.toPlainText().replaceAll('•  ', '- '), crisisReply); // the words exactly as sent
      await tester.pump(const Duration(seconds: 30));
      expect(find.byKey(const Key('crisis')), findsOneWidget);
      await tester.tap(find.byKey(const Key('crisis-close')));
      await tester.pump();
      expect(find.byKey(const Key('write-panel')), findsNothing);
    });
  });

  group('the Day', () {
    MonitorState withDay(Map<String, dynamic> day) =>
        replayedState().copyWith(day: () => Day.of(day), shown: () => Lookback.of(lookbackOf(ended: now)));

    DayPainter painter(WidgetTester tester) => tester.widget<CustomPaint>(find.byKey(const Key('day-timeline'))).painter! as DayPainter;

    String headline(WidgetTester tester) => tester.widget<Text>(find.byKey(const Key('headline'))).textSpan!.toPlainText();

    testWidgets('Look back opens on the day: the date, the lanes, and the way to other days', (tester) async {
      final rig = Rig(withDay(example('day')));
      await rig.pump(tester, tab: MonitorTab.lookBack, today: '2023-11-20');
      expect(headline(tester), 'Tuesday 14 November');
      expect(find.text('2 minutes recorded · 1 session · 1 note · 1 check-in · 1 mark. Hover or click a note to see the signal around it.'), findsOneWidget);
      final p = painter(tester);
      expect(p.notes.single.text, 'Coffee, then the planning call.');
      expect(p.day.segments, hasLength(1));
      expect(button(tester, const Key('previous-day')).onPressed, isNull); // the example has no other day
      expect(button(tester, const Key('next-day')).onPressed, isNull);
      await tester.tap(find.byKey(const Key('today')));
      await tester.pump();
      expect(rig.asked.days, [null]);
      expect(find.byKey(const Key('day-session-1')), findsOneWidget);
    });

    testWidgets('a note opens a card: its words as written and the signal around it', (tester) async {
      final rig = Rig(withDay(example('day')));
      await rig.pump(tester, tab: MonitorTab.lookBack);
      expect(find.byKey(const Key('note-card')), findsNothing);
      // hovering shows it, moving away hides it
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      addTearDown(mouse.removePointer);
      await mouse.moveTo(tester.getCenter(find.byKey(const Key('note-flag-0'))));
      await tester.pump();
      expect(find.byKey(const Key('note-card')), findsOneWidget);
      await mouse.moveTo(const Offset(5, 5));
      await tester.pump();
      expect(find.byKey(const Key('note-card')), findsNothing);
      // a click keeps it open
      await tester.tap(find.byKey(const Key('note-flag-0')));
      await tester.pump();
      expect(tester.widget<Text>(find.byKey(const Key('note-text'))).data, 'Coffee, then the planning call.');
      expect(find.text('alpha 25% · theta 22% · beta 14%'), findsNWidgets(2)); // the forehead and the ears
      expect(find.text('72 bpm'), findsOneWidget);
      expect(find.descendant(of: find.byKey(const Key('note-card')), matching: find.text('Experimental')), findsOneWidget);
      expect(painter(tester).lit, 0);
      await tester.tap(find.byKey(const Key('note-card-close')));
      await tester.pump();
      expect(find.byKey(const Key('note-card')), findsNothing);
    });

    testWidgets('a day steps to the one before and after; a sitting opens alone, and the day is one click back', (tester) async {
      final rig = Rig(withDay(dayOf()));
      await rig.pump(tester, tab: MonitorTab.lookBack, today: '2023-11-14');
      expect(button(tester, const Key('today')).onPressed, isNull); // already today
      await tester.tap(find.byKey(const Key('previous-day')));
      await tester.tap(find.byKey(const Key('next-day')));
      await tester.pump();
      expect(rig.asked.days, ['2023-11-13', '2023-11-16']);
      expect(painter(tester).day.segments, hasLength(3));
      // the rhythms of the ears on the switch
      await tester.tap(find.descendant(of: find.byKey(const Key('day-rhythms')), matching: find.text('Behind the ears')));
      await tester.pump();
      expect(painter(tester).ears, isTrue);
      await tester.tap(find.byKey(const Key('day-session-2')));
      await tester.pump();
      expect(rig.asked.sessions, [2]);
      expect(find.byKey(const Key('day-timeline')), findsNothing);
      expect(find.byKey(const Key('lookback')), findsOneWidget);
      await tester.tap(find.byKey(const Key('back-to-day')));
      await tester.pump();
      expect(find.byKey(const Key('day-timeline')), findsOneWidget);
    });

    testWidgets('an empty day says so and offers the nearest days', (tester) async {
      final rig = Rig(withDay({'date': '2023-11-15', 'start': dayStart + 86400, 'end': dayStart + 2 * 86400, 'previous': '2023-11-14', 'next': '2023-11-16'}));
      await rig.pump(tester, tab: MonitorTab.lookBack);
      expect(find.byKey(const Key('day-empty')), findsOneWidget);
      expect(find.byKey(const Key('day-timeline')), findsNothing);
      expect(find.text('‹ Tue 14 Nov'), findsOneWidget);
      await tester.tap(find.byKey(const Key('nearest-next')));
      await tester.pump();
      expect(rig.asked.days, ['2023-11-16']);
    });

    for (final size in const [Size(1280, 830), Size(1024, 768)]) {
      testWidgets('the day fits at ${size.width.toInt()} with its card open, forehead and ears', (tester) async {
        final rig = Rig(withDay(dayOf()));
        await rig.pump(tester, tab: MonitorTab.lookBack, size: size);
        for (var i = 0; i < 3; i++) {
          await tester.tap(find.byKey(Key('note-flag-$i')));
          await tester.pump();
          expect(find.byKey(const Key('note-card')), findsOneWidget);
          final card = tester.getRect(find.byKey(const Key('note-card')));
          expect(card.right, lessThanOrEqualTo(size.width));
          expect(card.bottom, lessThanOrEqualTo(size.height));
        }
        await tester.tap(find.descendant(of: find.byKey(const Key('day-rhythms')), matching: find.text('Behind the ears')));
        await tester.pump();
        expect(tester.takeException(), isNull);
      });
    }
  });
}
