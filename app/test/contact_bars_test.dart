// 036: each sensor's contact as a phone's signal bars, not a glowing circle. Four bars reading
// clean, three settling, two touching but noisy or not clean yet, one an ear touching on and off,
// none not touching or nothing yet; drawn in the status colours, which grade the signal only.

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mufuse_strip/src/monitor_fit.dart';
import 'package:mufuse_strip/src/monitor_head.dart';
import 'package:mufuse_strip/src/monitor_live.dart';
import 'package:mufuse_strip/src/monitor_paint.dart';
import 'package:mufuse_strip/src/monitor_parts.dart';
import 'package:mufuse_strip/src/monitor_renders.dart';
import 'package:mufuse_strip/src/theme.dart';

import 'fonts.dart';
import 'monitor_fixture.dart';
import 'monitor_rig.dart';

void main() {
  setUpAll(loadFonts);

  test('a forehead sensor: 4 reading, 3 settling, 2 noisy, 0 not touching or nothing yet', () {
    for (final s in ['AF7', 'AF8']) {
      expect(signalBars(s, 'good', true), 4);
      expect(signalBars(s, 'settling', true), 3);
      expect(signalBars(s, 'noisy', true), 2);
      expect(signalBars(s, 'none', true), 0);
      expect(signalBars(s, null, true), 0);
    }
  });

  test('an ear: 4 only while counted, 2 not clean yet, 3 settling, 1 on and off, 0 not touching', () {
    for (final s in ['TP9', 'TP10']) {
      expect(signalBars(s, 'good', true), 4);
      expect(signalBars(s, 'good'), 2); // touching, not clean yet (018)
      expect(signalBars(s, 'settling'), 3);
      expect(signalBars(s, 'noisy'), 1); // Fit says "touching on and off"
      expect(signalBars(s, 'none'), 0);
      expect(signalBars(s, null), 0);
    }
  });

  test('the bars keep the word and colour each sensor already has', () {
    final marks = {
      for (final m in SensorMark.all((s) => const {'AF7': 'good', 'AF8': 'noisy', 'TP9': 'good', 'TP10': 'none'}[s])) m.name: m,
    };
    expect((marks['AF7']!.bars, marks['AF7']!.word, marks['AF7']!.colour), (4, 'reading', scopeGreen));
    expect((marks['AF8']!.bars, marks['AF8']!.word, marks['AF8']!.colour), (2, 'noisy', fairAmber));
    expect((marks['TP9']!.bars, marks['TP9']!.word, marks['TP9']!.colour), (2, 'not clean yet', fairAmber));
    expect((marks['TP10']!.bars, marks['TP10']!.word, marks['TP10']!.colour), (0, 'not touching', clipRed));
  });

  testWidgets('Live: the head and each sensor row show bars; no glow, no dashed rings', (tester) async {
    final rig = Rig(replayedState()); // TP9 touching and counted, TP10 settling
    await rig.pump(tester);
    final head = tester.widget<CustomPaint>(find.byKey(const Key('head'))).painter! as RenderMarksPainter;
    expect({for (final m in head.sensors) m.name: m.bars}, {'AF7': 4, 'AF8': 4, 'TP9': 4, 'TP10': 3});
    expect(head.note, headNote);
    expect(headNote, contains('bars'));
    expect(headNote, isNot(contains('glow')));
    expect(headNote, isNot(contains('dashed')));
    for (final (s, n) in const [('AF7', 4), ('AF8', 4), ('TP9', 4), ('TP10', 3)]) {
      expect(tester.widget<SignalBars>(find.byKey(Key('bars-$s'))).bars, n);
    }
    // the next second TP9 still touches, but is not counted: two bars, amber
    await rig.second(tester, now + 1);
    final bars = tester.widget<SignalBars>(find.byKey(const Key('bars-TP9')));
    expect((bars.bars, bars.colour), (2, fairAmber));
  });

  testWidgets('Fit: the head and the checklist show the same bars', (tester) async {
    final rig = Rig(replayedState(contact: const {'AF7': 'good', 'AF8': 'noisy', 'TP9': 'none', 'TP10': 'settling'}));
    await rig.pump(tester, tab: MonitorTab.fit);
    final head = tester.widget<CustomPaint>(find.byKey(const Key('head'))).painter! as RenderMarksPainter;
    final drawn = {for (final m in head.sensors) m.name: m.bars};
    expect(drawn, {'AF7': 4, 'AF8': 2, 'TP9': 0, 'TP10': 3});
    for (final MapEntry(key: s, value: n) in drawn.entries) {
      expect(tester.widget<SignalBars>(find.byKey(Key('bars-$s'))).bars, n);
    }
    expect(fitHeadNote, isNot(contains('Dashed')));
    expect(tester.takeException(), isNull);
  });

  testWidgets('the bars widget paints four bars, the empty ones outlined', (tester) async {
    for (final n in [0, 1, 2, 3, 4]) {
      await tester.pumpWidget(
        Center(
          child: SignalBars(n, colour: scopeGreen, key: const Key('b')),
        ),
      );
      expect(tester.getSize(find.byKey(const Key('b'))), SignalBars.sizeFor(12));
      expect(tester.takeException(), isNull);
    }
  });

  test('an empty bar is always a faint outline, so "not touching" never looks like full bars (041)', () {
    for (final bars in [0, 1, 2, 3]) {
      for (var i = bars; i < 4; i++) {
        final (filled, colour) = signalBarLook(i, bars, clipRed);
        expect(filled, isFalse);
        expect(colour, isNot(clipRed));
      }
    }
    expect(signalBarLook(0, 1, scopeGreen), (true, scopeGreen));
  });
}
