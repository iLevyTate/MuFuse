import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mufuse_strip/src/window_fit.dart';

/// Content whose natural height the test sets.
class Tall extends StatelessWidget {
  const Tall(this.height, {super.key});
  final double height;

  @override
  Widget build(BuildContext context) => Column(mainAxisSize: MainAxisSize.min, children: [
        SizedBox(height: height, width: 100),
      ]);
}

void main() {
  testWidgets('the window is asked for the height of its content, again when it changes', (tester) async {
    final asked = <Object?>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(windowChannel, (call) async {
      asked.add((call.method, call.arguments));
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(windowChannel, null));

    await tester.pumpWidget(const MaterialApp(home: WindowFit(child: Tall(64))));
    await tester.pump();
    expect(asked.last, ('setHeight', 64.0));

    await tester.pumpWidget(const MaterialApp(home: WindowFit(child: Tall(535))));
    await tester.pump();
    expect(asked.last, ('setHeight', 535.0));

    final before = asked.length;
    await tester.pump();
    expect(asked.length, before); // the same height is not asked twice
  });

  testWidgets('content taller than the window is laid out whole while the window grows', (tester) async {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(windowChannel, (call) async => null);
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(windowChannel, null));
    await tester.binding.setSurfaceSize(const Size(824, 100));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const MaterialApp(home: WindowFit(child: Tall(535))));
    await tester.pump();
    expect(tester.getSize(find.byType(Tall)).height, 535);
    expect(tester.takeException(), isNull);
  });

  testWidgets('without the channel the content fits inside the window instead', (tester) async {
    // A runner without `mufuse/window` (Linux, macOS for now): the engine answers MissingPluginException.
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(windowChannel, (call) async {
      throw MissingPluginException();
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(windowChannel, null));
    await tester.binding.setSurfaceSize(const Size(824, 251));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const MaterialApp(
      home: WindowFit(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          SizedBox(height: 64),
          Flexible(child: SizedBox(height: 470)),
        ]),
      ),
    ));
    await tester.pumpAndSettle(); // the failed call comes back, the strip stops asking
    expect(tester.takeException(), isNull);
    expect(tester.getSize(find.byType(Column)).height, lessThanOrEqualTo(251));
  });
}
