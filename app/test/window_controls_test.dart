// 029: the windows have no system title bar; their own bars move, shrink, grow and close them.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mufuse_strip/src/window_controls.dart';
import 'package:mufuse_strip/src/window_fit.dart';

void main() {
  final asked = <String>[];
  setUp(() {
    asked.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(windowChannel, (call) async {
      asked.add(call.method);
      return null;
    });
  });
  tearDown(() => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(windowChannel, null));

  Widget bar({bool maximize = true}) => MaterialApp(
        home: Scaffold(
          body: SizedBox(
            height: 64,
            child: WindowDrag(
              maximize: maximize,
              child: Row(children: [
                TextButton(key: const Key('inside'), onPressed: () => asked.add('button'), child: const Text('a button')),
                const Spacer(),
                WindowButtons(maximize: maximize),
              ]),
            ),
          ),
        ),
      );

  testWidgets('dragging an empty part of the bar moves the window; a button stays a button', (tester) async {
    await tester.pumpWidget(bar());
    await tester.dragFrom(const Offset(400, 32), const Offset(60, 10));
    expect(asked, ['startDrag']);
    await tester.tap(find.byKey(const Key('inside')));
    expect(asked, ['startDrag', 'button']);
    await tester.pumpAndSettle();
  });

  testWidgets('minimise, maximise and close; double-clicking the bar maximises', (tester) async {
    await tester.pumpWidget(bar());
    await tester.tap(find.byKey(const Key('window-minimize')));
    await tester.tap(find.byKey(const Key('window-maximize')));
    await tester.tap(find.byKey(const Key('window-close')));
    await tester.pumpAndSettle();
    expect(asked, ['minimize', 'toggleMaximize', 'close']);
    asked.clear();
    await tester.tapAt(const Offset(400, 32));
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tapAt(const Offset(400, 32));
    await tester.pumpAndSettle();
    expect(asked, ['toggleMaximize']);
  });

  testWidgets('the strip neither maximises nor shows the button for it', (tester) async {
    await tester.pumpWidget(bar(maximize: false));
    expect(find.byKey(const Key('window-maximize')), findsNothing);
    await tester.tapAt(const Offset(400, 32));
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tapAt(const Offset(400, 32));
    await tester.pumpAndSettle();
    expect(asked, isEmpty);
  });

  testWidgets('without the runner (tests, other systems) nothing breaks', (tester) async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(windowChannel, null);
    await tester.pumpWidget(bar());
    await tester.tap(find.byKey(const Key('window-close')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
