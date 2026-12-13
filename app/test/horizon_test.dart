import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mufuse_strip/src/horizon.dart';
import 'package:mufuse_strip/src/strip_state.dart';

void main() {
  test('a time becomes its share of the session, start at 0 and now at 1', () {
    expect(xOf(100, started: 100, now: 200), 0.0);
    expect(xOf(150, started: 100, now: 200), 0.5);
    expect(xOf(200, started: 100, now: 200), 1.0);
  });

  test('times outside the session stay on the line', () {
    expect(xOf(50, started: 100, now: 200), 0.0);
    expect(xOf(260, started: 100, now: 200), 1.0);
    expect(xOf(100, started: 100, now: 100), 1.0); // no session length yet: everything is now
  });

  testWidgets('it draws every kind of moment without error', (tester) async {
    await tester.pumpWidget(const Directionality(
      textDirection: TextDirection.ltr,
      child: SizedBox(
        width: 800,
        height: 14,
        child: Horizon(started: 0, now: 600, moments: [
          Moment(MomentKind.shift, 100, end: 160, series: 'blinks_per_min'),
          Moment(MomentKind.shift, 500, series: 'hr_bpm'), // still open
          Moment(MomentKind.checkin, 300),
          Moment(MomentKind.mark, 420),
        ]),
      ),
    ));
    expect(find.byKey(const Key('horizon')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
