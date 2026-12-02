// One monitor window (036). The strip's "monitor" pill starts this program again with `--monitor`;
// clicks while that window is still starting start nothing more, and a later click starts it again,
// whose runner finds the window already open, brings it to the front and exits
// (windows/runner/main.cpp).

class MonitorOpener {
  MonitorOpener({required this.start, DateTime Function()? now, this.settle = const Duration(seconds: 3)}) : _now = now ?? DateTime.now;

  /// Starts the monitor process.
  final Future<void> Function() start;

  /// How long after a start further clicks are ignored: about the time the window takes to open.
  final Duration settle;
  final DateTime Function() _now;
  DateTime? _last;

  Future<void> open() async {
    final t = _now();
    final last = _last;
    if (last != null && t.difference(last) < settle) return;
    _last = t;
    try {
      await start();
    } on Exception {
      _last = null; // nothing was started: the next click tries again; the strip carries on
    }
  }
}
