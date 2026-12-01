// The live charts' clock (025). Raw samples come in four batches a second and judged seconds once
// a second; drawn as they come, every chart stood still and then jumped. Each chart is drawn a
// moment behind the newest data instead and moved on every frame, so it glides. The clock stops
// once it has caught up, so a still window costs nothing and a test can settle.

import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import 'monitor_state.dart';

/// One stream's shown end: moving at the speed of time, never past the newest data.
class Glide {
  Glide({required this.period});

  final double period; // how often new data arrives (s)
  double? _latest, _shown;

  /// How far behind the newest data the charts are drawn (s).
  double get lag =>
      (_latest == null || _shown == null) ? 0 : _latest! - _shown!;

  /// New data up to `t`. The first is shown at once; far behind (a stall, the window opened
  /// again) it jumps to one period behind; data from before the newest starts again.
  void feed(double t) {
    final latest = _latest;
    if (latest != null && t == latest) return;
    if (latest == null || t < latest) {
      _latest = _shown = t;
      return;
    }
    _latest = t;
    if (t - _shown! > 4 * period) _shown = t - period;
  }

  /// Moves on by `dt` seconds; true while there is still data ahead.
  bool step(double dt) {
    final shown = _shown, latest = _latest;
    if (shown == null || latest == null) return false;
    final speed = latest - shown > 1.5 * period
        ? 1.25
        : 1.0; // bunched batches: catch up a little
    _shown = math.min(latest, shown + dt * speed);
    return _shown! < latest;
  }

  /// Where to end a chart whose newest point is at `last`.
  double endFor(double last) => last - lag;
}

/// The raw stream's and the seconds' glides; painters repaint when it moves.
class LiveClock extends ChangeNotifier {
  final raw = Glide(period: .25);
  final seconds = Glide(period: 1);

  void moved() => notifyListeners();
}

/// Holds the clock for the window's pages and moves it while there is data to catch up to.
class LiveClockHost extends StatefulWidget {
  const LiveClockHost({super.key, required this.state, required this.child});
  final MonitorState state;
  final Widget child;

  @override
  State<LiveClockHost> createState() => _LiveClockHostState();
}

class _LiveClockHostState extends State<LiveClockHost>
    with SingleTickerProviderStateMixin {
  final _clock = LiveClock();
  late final Ticker _ticker = createTicker(_tick);
  Duration _last = Duration.zero;

  @override
  void initState() {
    super.initState();
    _feed();
  }

  @override
  void didUpdateWidget(LiveClockHost old) {
    super.didUpdateWidget(old);
    _feed();
  }

  void _feed() {
    final s = widget.state;
    if (s.eeg.t.isNotEmpty) _clock.raw.feed(s.eeg.t.last);
    if (s.seconds.isNotEmpty) _clock.seconds.feed(s.seconds.last.t);
    if (!_ticker.isActive && (_clock.raw.lag > 0 || _clock.seconds.lag > 0)) {
      _last = Duration.zero;
      _ticker.start();
    }
  }

  void _tick(Duration elapsed) {
    final dt = (elapsed - _last).inMicroseconds / 1e6;
    _last = elapsed;
    final a = _clock.raw.step(dt);
    final b = _clock.seconds.step(dt);
    _clock.moved();
    if (!a && !b) _ticker.stop();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      LiveClockScope(clock: _clock, child: widget.child);
}

class LiveClockScope extends InheritedWidget {
  const LiveClockScope({super.key, required this.clock, required super.child});
  final LiveClock clock;

  /// The window's clock, or null where there is none (charts then end at their newest data).
  static LiveClock? of(BuildContext context) =>
      context.getInheritedWidgetOfExactType<LiveClockScope>()?.clock;

  @override
  bool updateShouldNotify(LiveClockScope old) => old.clock != clock;
}

/// How much `sensor` picks up right now, 0 to 1: the spread of its last 0.4 s up to `end`
/// around its 2 s mean, against 20 µV (a blink fills it). Null with no samples.
double? liveLevel(Trace trace, String sensor, double end) {
  final v = trace.v[sensor];
  if (v == null) return null;
  var n = 0, sum = 0.0;
  for (var i = trace.t.length - 1; i >= 0 && trace.t[i] > end - 2; i--) {
    if (trace.t[i] <= end && v[i].isFinite) {
      sum += v[i];
      n++;
    }
  }
  if (n == 0) return null;
  final mean = sum / n;
  var m = 0, sq = 0.0;
  for (var i = trace.t.length - 1; i >= 0 && trace.t[i] > end - .4; i--) {
    if (trace.t[i] <= end && v[i].isFinite) {
      sq += (v[i] - mean) * (v[i] - mean);
      m++;
    }
  }
  if (m == 0) return null;
  return math.sqrt((math.sqrt(sq / m) / 20).clamp(0.0, 1.0));
}

/// A value that moves to each new reading over most of a second instead of jumping (025): a
/// rhythm's bar and its number. No reading shows at once.
class Glides extends StatelessWidget {
  const Glides({super.key, required this.value, required this.builder});
  final double? value;
  final Widget Function(double? value) builder;

  static const duration = Duration(milliseconds: 700);

  @override
  Widget build(BuildContext context) {
    final v = value;
    if (v == null) return builder(null);
    return TweenAnimationBuilder<double>(
      tween: Tween(end: v),
      duration: duration,
      curve: Curves.easeOutCubic,
      builder: (_, shown, _) => builder(shown),
    );
  }
}
