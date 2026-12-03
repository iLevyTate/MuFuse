// 036: one monitor window. Clicks on the strip's "monitor" pill while the window is starting start
// nothing more; a later click starts the program again, whose runner brings the open window to the
// front and exits (windows/runner/main.cpp).

import 'package:flutter_test/flutter_test.dart';
import 'package:mufuse_strip/src/monitor_opener.dart';

void main() {
  test('clicks while the window starts are ignored; a later one asks again', () async {
    var now = DateTime(2026, 12, 2, 10);
    var started = 0;
    final opener = MonitorOpener(start: () async => started++, now: () => now);
    await opener.open();
    await opener.open();
    now = now.add(const Duration(milliseconds: 2900));
    await opener.open();
    expect(started, 1);
    now = now.add(const Duration(milliseconds: 200)); // 3.1 s after the first
    await opener.open();
    expect(started, 2);
  });

  test('a start that fails does not hold the next click back', () async {
    var now = DateTime(2026, 12, 2, 10);
    var tries = 0;
    final opener = MonitorOpener(
      start: () async {
        tries++;
        throw Exception('nothing to start');
      },
      now: () => now,
    );
    await opener.open();
    await opener.open();
    expect(tries, 2);
  });
}
