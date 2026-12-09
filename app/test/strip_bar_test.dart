import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'fonts.dart';
import 'package:mufuse_strip/src/strip_bar.dart';
import 'package:mufuse_strip/src/strip_state.dart';
import 'package:mufuse_strip/src/theme.dart';

const live = StripState(
  connected: true,
  sensors: {'AF7': 'good', 'AF8': 'good'},
  link: 'streaming',
  elapsed: 2530,
  line: 'blinks higher · heart rate steady',
);

Future<List<String>> pumpBar(
  WidgetTester tester,
  StripState state, {
  bool engineRunning = true,
  Future<String?> Function()? onMark,
}) async {
  final pressed = <String>[];
  await tester.pumpWidget(MaterialApp(
    theme: stripTheme(),
    home: Material(
      color: canvas,
      child: SizedBox(
        width: 840,
        child: StripBar(
          state: state,
          engineRunning: engineRunning,
          onCheckIn: () => pressed.add('check in'),
          onChat: () => pressed.add('chat'),
          onMark: onMark ?? () async => null,
          onSnooze: () => pressed.add('snooze'),
        ),
      ),
    ),
  ));
  return pressed;
}

void main() {
  setUpAll(loadFonts);

  testWidgets('a live strip shows signal, clock and the line, its first change in bold', (tester) async {
    await pumpBar(tester, live);
    expect(find.text('forehead reading'), findsOneWidget);
    expect(find.text('42:10'), findsOneWidget);
    expect(find.text('blinks higher · heart rate steady'), findsOneWidget);
    final line = tester.widget<Text>(find.byKey(const Key('line')));
    final first = (line.textSpan! as TextSpan).children!.first as TextSpan;
    expect((first.text, first.style!.fontWeight), ('blinks higher', FontWeight.w600));
    expect(find.byKey(const Key('logo')), findsOneWidget);
    expect(find.byKey(const Key('horizon')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('only measures that moved are bold', (tester) async {
    await pumpBar(tester, const StripState(connected: true, line: 'alpha usual · blinks a little higher · heart rate steady'));
    final line = tester.widget<Text>(find.byKey(const Key('line')));
    final bold = [
      for (final s in (line.textSpan! as TextSpan).children!.cast<TextSpan>())
        if (s.style?.fontWeight == FontWeight.w600) s.text,
    ];
    expect(bold, ['blinks a little higher']);
    expect(find.text('alpha usual · blinks a little higher · heart rate steady'), findsOneWidget);
  });

  testWidgets('a line that is not a list of measures is not bold', (tester) async {
    await pumpBar(tester, const StripState(connected: true, line: 'learning your baseline'));
    final line = tester.widget<Text>(find.byKey(const Key('line')));
    final first = (line.textSpan! as TextSpan).children!.first as TextSpan;
    expect(first.style?.fontWeight, isNot(FontWeight.w600));
  });

  testWidgets('an open chat keeps its short label, so the line keeps its room', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: stripTheme(),
      home: Material(
        child: SizedBox(
          width: 840,
          child: StripBar(
            state: live,
            engineRunning: true,
            chatOpen: true,
            onCheckIn: () {},
            onChat: () {},
            onMark: () async => null,
            onSnooze: () {},
          ),
        ),
      ),
    ));
    expect(find.text('chat'), findsOneWidget);
    expect(find.byTooltip('close chat'), findsOneWidget);
  });

  testWidgets('the buttons call back', (tester) async {
    final pressed = await pumpBar(tester, live);
    await tester.tap(find.text('check in'));
    await tester.tap(find.text('chat'));
    await tester.tap(find.byTooltip('snooze check-ins for an hour'));
    expect(pressed, ['check in', 'chat', 'snooze']);
  });

  testWidgets('the monitor pill opens the monitor window through its callback', (tester) async {
    var opened = 0;
    await tester.pumpWidget(MaterialApp(
      theme: stripTheme(),
      home: Material(
        color: canvas,
        child: SizedBox(
          width: 840,
          child: StripBar(
            state: live,
            engineRunning: true,
            onCheckIn: () {},
            onChat: () {},
            onMark: () async => null,
            onSnooze: () {},
            onMonitor: () => opened++,
          ),
        ),
      ),
    ));
    expect(find.byTooltip('open the monitor window'), findsOneWidget);
    await tester.tap(find.text('monitor'));
    expect(opened, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('without a way to open it there is no monitor pill', (tester) async {
    await pumpBar(tester, live);
    expect(find.text('monitor'), findsNothing);
  });

  testWidgets('a mark the engine took says so, then goes back', (tester) async {
    await pumpBar(tester, live);
    await tester.tap(find.text('mark'));
    await tester.pump();
    expect(find.text('marked ✓'), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('marked ✓'), findsNothing);
    expect(find.text('mark'), findsOneWidget);
  });

  testWidgets('a mark the engine refused does not say marked', (tester) async {
    await pumpBar(tester, live, onMark: () async => 'not connected');
    await tester.tap(find.text('mark'));
    await tester.pump();
    expect(find.text('marked ✓'), findsNothing);
  });

  testWidgets('snoozed shows a chip, and the moon can be pressed to resume (040)', (tester) async {
    final pressed = await pumpBar(tester, const StripState(connected: true, snoozed: true, line: 'blinks usual'));
    expect(find.text('snoozed'), findsOneWidget); // no end time from the engine: the plain word
    await tester.tap(find.byTooltip('check-ins snoozed · click to resume'));
    expect(pressed, isNotEmpty);
  });

  testWidgets('a poor signal names the sensor and the dot grades the signal', (tester) async {
    await pumpBar(
      tester,
      const StripState(
        connected: true,
        link: 'streaming',
        sensors: {'AF7': 'good', 'AF8': 'none'},
        line: 'fix AF8 first: no readings',
      ),
    );
    expect(find.text('fix AF8'), findsOneWidget);
    expect(find.text('fix AF8 first: no readings'), findsOneWidget);
    final dot = tester.widget<Container>(find.byKey(const Key('dot')));
    expect((dot.decoration! as BoxDecoration).color, fairAmber);
  });

  testWidgets('without an engine it shows the command, and a tap copies it', (tester) async {
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') copied = (call.arguments as Map)['text'] as String;
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
    await pumpBar(tester, const StripState(), engineRunning: false);
    expect(find.text('Engine not running'), findsOneWidget);
    await tester.tap(find.text(startCommand));
    await tester.pump();
    expect(copied, startCommand);
    expect(find.text('copied'), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
  });

  // 042: a low battery is the likeliest reason a band drops and will not come back
  test('the battery warns in amber at 20% or less and in red at 10% or less', () {
    expect(lowBattery(null), isNull);
    expect(lowBattery(64), isNull);
    expect(lowBattery(20), fairAmber);
    expect(lowBattery(10), clipRed);
  });

  testWidgets('the strip shows the battery only when it is low', (tester) async {
    await pumpBar(tester, const StripState(connected: true, line: 'blinks usual', battery: 64));
    expect(find.byKey(const Key('battery')), findsNothing);
    await pumpBar(tester, const StripState(connected: true, line: 'blinks usual', battery: 8));
    expect(find.text('battery 8%'), findsOneWidget);
  });
}
