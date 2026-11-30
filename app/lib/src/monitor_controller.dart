// Keeps the monitor window connected to the engine (015 decision 9): the same serve.json and
// events as the strip, plus the `monitor` lease. The stream runs only while a window holds the
// lease, so the window renews it every 10 s and gives it back when it closes.

import 'dart:async';

import 'package:flutter/foundation.dart';

import 'controller.dart';
import 'monitor_state.dart';
import 'serve_file.dart';

/// Starts a repeating timer; `Timer.periodic` in the app, a hand-fired fake in tests.
typedef Every = Timer Function(Duration period, void Function() tick);

Timer _periodic(Duration period, void Function() tick) => Timer.periodic(period, (_) => tick());

class MonitorController extends ChangeNotifier {
  MonitorController({
    FindEngine? find,
    Connect? connect,
    Every? every,
    this.retry = const Duration(seconds: 3),
    this.renew = const Duration(seconds: 10),
    this.refresh = const Duration(minutes: 1),
  })  : _find = find ?? readServeFile,
        _connect = connect ?? ServeClientLink.new,
        _every = every ?? _periodic;

  final FindEngine _find;
  final Connect _connect;
  final Every _every;
  final Duration retry;
  final Duration renew; // well inside the engine's 30 s lease
  final Duration refresh; // how often the session timeline on Live is fetched again

  MonitorState state = const MonitorState();
  bool engineRunning = false;
  String? lastError;
  EngineLink? _link;
  final List<Timer> _timers = [];
  bool _stopped = false;

  /// Runs until `close`: connect, take the lease, follow; on any failure wait `retry` and start again.
  Future<void> run() async {
    while (!_stopped) {
      final info = await _find();
      if (info != null && !_stopped) {
        final link = _connect(info);
        _link = link;
        unawaited(_lease(true));
        unawaited(_refreshCurrent());
        _timers
          ..add(_every(renew, () => unawaited(_lease(true))))
          ..add(_every(refresh, () => unawaited(_refreshCurrent())));
        try {
          await for (final message in link.events()) {
            if (_stopped) break;
            engineRunning = true;
            state = reduceMonitor(state, message);
            notifyListeners();
          }
        } catch (_) {
          // Refused, reset or gone: the engine is not (or no longer) there.
        } finally {
          _cancelTimers();
          if (!_stopped) {
            link.close();
            _link = null;
          }
        }
      }
      if (_stopped) break;
      engineRunning = false;
      state = state.copyWith(connected: false);
      notifyListeners();
      await Future<void>.delayed(retry);
    }
  }

  void _notify() {
    if (!_stopped) notifyListeners();
  }

  void _cancelTimers() {
    for (final t in _timers) {
      t.cancel();
    }
    _timers.clear();
  }

  Future<void> _lease(bool on) => _command({'type': 'monitor', 'on': on});

  /// The reason it failed (null when it went through) and the engine's reply.
  Future<(String?, Map<String, dynamic>)> _command(Map<String, Object?> body) async {
    final link = _link;
    if (link == null) return ('not connected', <String, dynamic>{});
    var reply = <String, dynamic>{};
    String? error;
    try {
      reply = await link.command(body);
      error = reply['type'] == 'ok' ? null : '${reply['error'] ?? 'refused'}';
    } catch (e) {
      error = 'not connected';
    }
    if (!_stopped) lastError = error;
    _notify();
    return (error, reply);
  }

  Future<void> _refreshCurrent() async {
    final (error, reply) = await _command({'type': 'lookback'});
    final body = reply['lookback'];
    if (error == null && body is Map<String, dynamic>) {
      state = state.copyWith(current: () => Lookback.of(body));
      _notify();
    }
  }

  /// Mark a moment ("moment" or "doesn't match how I feel"); kept at the engine's time once taken.
  Future<String?> mark(String label) async {
    final (error, reply) = await _command({'type': 'mark', 'label': label});
    if (error == null) {
      state = state.withMark((reply['t'] as num?)?.toDouble() ?? state.now, label);
      _notify();
    }
    return error;
  }

  /// Look back: list the sessions, then show `session` (the latest when null).
  Future<String?> openLookback([int? session]) async {
    final (error, reply) = await _command({'type': 'sessions'});
    if (error != null) return error;
    state = state.copyWith(sessions: sessionsOf(reply));
    _notify();
    final id = session ?? (state.sessions.isEmpty ? null : state.sessions.last.id);
    return show(id);
  }

  /// Show one session in Look back (the current one when null).
  Future<String?> show(int? session) async {
    final (error, reply) = await _command({'type': 'lookback', 'session': ?session});
    final body = reply['lookback'];
    if (error == null && body is Map<String, dynamic>) {
      state = state.copyWith(shown: () => Lookback.of(body));
      _notify();
    }
    return error;
  }

  int? _neighbour(int step) {
    final ids = [for (final r in state.sessions) r.id];
    final at = ids.indexOf(state.shown?.id ?? -1);
    final i = at + step;
    return at < 0 || i < 0 || i >= ids.length ? null : ids[i];
  }

  bool get hasPrevious => _neighbour(-1) != null;
  bool get hasNext => _neighbour(1) != null;

  Future<String?> previousSession() async => hasPrevious ? show(_neighbour(-1)) : null;
  Future<String?> nextSession() async => hasNext ? show(_neighbour(1)) : null;

  /// Give the lease back and stop; the window calls this as it closes.
  Future<void> close() async {
    if (_stopped) return;
    _stopped = true;
    _cancelTimers();
    final link = _link;
    _link = null;
    if (link != null) {
      try {
        await link.command({'type': 'monitor', 'on': false}).timeout(const Duration(seconds: 2));
      } catch (_) {
        // The lease runs out by itself within 30 s.
      }
    }
    link?.close();
  }

  @override
  void dispose() {
    unawaited(close());
    super.dispose();
  }
}
