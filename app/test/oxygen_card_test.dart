// 016 stage d2: the live blood-oxygen card says what state it is in and how far to trust it.

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mufuse_strip/src/monitor_live.dart';
import 'package:mufuse_strip/src/monitor_state.dart';
import 'package:mufuse_strip/src/strip_view.dart';

import 'examples.dart';
import 'fonts.dart';

Future<void> _pump(WidgetTester tester, Map<String, dynamic> oxygen) async {
  final second = Second.of({...example('monitor_second'), 'oxygen': oxygen});
  await tester.pumpWidget(MaterialApp(
    theme: stripTheme(),
    home: Scaffold(body: SizedBox(width: 380, child: BloodOxygenCard(state: MonitorState(seconds: [second])))),
  ));
}

void main() {
  setUpAll(loadFonts);

  test('the example second carries a reading', () {
    final o = Second.of(example('monitor_second')).oxygen;
    expect(o.state, 'reading');
    expect(o.outer, closeTo(.0412, 1e-9));
    expect(o.inner, closeTo(.0093, 1e-9));
  });

  test('a missing or unknown oxygen block is off', () {
    expect(Second.of({'t': 1.0}).oxygen.state, 'off');
    expect(Oxygen.of({'state': 'something'}).state, 'off');
  });

  testWidgets('settling says how long is left', (tester) async {
    await _pump(tester, {'state': 'settling', 'settle_left_s': 12.3});
    expect(find.byKey(const Key('oxygen-settling')), findsOneWidget);
    expect(find.textContaining('13 s left'), findsOneWidget);
    expect(find.text('Experimental'), findsOneWidget);
  });

  testWidgets('off says why', (tester) async {
    await _pump(tester, {'state': 'off'});
    expect(find.byKey(const Key('oxygen-off')), findsOneWidget);
    expect(find.byKey(const Key('oxygen-trace')), findsNothing);
  });

  testWidgets('reading draws the trace with the caveat beside it', (tester) async {
    await _pump(tester, example('monitor_second')['oxygen'] as Map<String, dynamic>);
    expect(find.byKey(const Key('oxygen-trace')), findsOneWidget);
    expect(find.text(BloodOxygenCard.caveat), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
