// Keeps the monitor window connected to the engine (015 decision 9): the same serve.json and
// events as the strip, plus the `monitor` lease. The stream runs only while a window holds the
// lease, so the window renews it every 10 s and gives it back when it closes.

import 'dart:async';

import 'package:flutter/foundation.dart';

import 'controller.dart';
import 'first_run.dart';
import 'monitor_state.dart';
import 'notes.dart';
import 'serve_file.dart';

/// Starts a repeating timer; `Timer.periodic` in the app, a hand-fired fake in tests.
typedef Every = Timer Function(Duration period, void Function() tick);

Timer _periodic(Duration period, void Function() tick) => Timer.periodic(period, (_) => tick());

class MonitorController extends ChangeNotifier {
  MonitorController({
    FindEngine? find,
    Connect? connect,
    Every? every,
    this._marker,
    this.onForgotten,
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
  final VoidCallback? onForgotten; // Delete everything went through and the engine has gone

  FirstRunMarker? _marker;
  FirstRunMarker get _firstRun => _marker ??= FirstRunMarker();

  MonitorState state = const MonitorState();
  bool engineRunning = false;
  String? lastError;
  EngineLink? _link;
  final List<Timer> _timers = [];
  Timer? _modelPoll;
  bool _stopped = false;

  /// Whether the window shows first run: until it is finished or skipped once (decision 33).
  late bool firstRun = !_firstRun.done;

  /// Runs until `close`: connect, take the lease, follow; on any failure wait `retry` and start again.
  Future<void> run() async {
    while (!_stopped) {
      final info = await _find();
      if (info != null && !_stopped) {
        final link = _connect(info);
        _link = link;
        unawaited(_lease(true));
        unawaited(_refreshCurrent());
        if (state.notes.isEmpty) unawaited(_loadNotes());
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
        if (state.forgetting && !_stopped) {
          // The engine stopped to delete everything: nothing is left for this window to show.
          _stopped = true;
          onForgotten?.call();
          break;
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

  /// The reason it failed (null when it went through) and the engine's reply, whose type is `ok`.
  Future<(String?, Map<String, dynamic>)> _command(Map<String, Object?> body, {String ok = 'ok'}) async {
    final link = _link;
    if (link == null) return ('not connected', <String, dynamic>{});
    var reply = <String, dynamic>{};
    String? error;
    try {
      reply = await link.command(body);
      error = reply['type'] == ok ? null : '${reply['error'] ?? 'refused'}';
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

  /// Write a note (019): kept by the engine with its moment and session. The reason it failed
  /// (null when kept) and the fixed crisis reply when the words call for it.
  Future<(String?, String?)> writeNote(String text, List<String> tags) async {
    final (error, reply) = await _command({'type': 'journal_add', 'text': text, 'tags': tags});
    if (error != null) return (error, null);
    final day = state.day;
    if (day != null) unawaited(openDay(day.date)); // the note shows on the day at once
    return (null, reply['crisis'] as String?);
  }

  /// Look back's Day (019): `date` (YYYY-MM-DD), or today when null.
  Future<String?> openDay([String? date]) async {
    final (error, reply) = await _command({'type': 'day', 'date': ?date});
    final body = reply['day'];
    if (error == null && body is Map<String, dynamic>) {
      state = state.copyWith(day: () => Day.of(body));
      _notify();
    }
    return error;
  }

  /// Look back: today's whole day, the sessions, and `session` (the latest when null) ready to open.
  Future<String?> openLookback([int? session]) async {
    final (error, reply) = await _command({'type': 'sessions'});
    if (error != null) return error;
    state = state.copyWith(sessions: sessionsOf(reply));
    _notify();
    unawaited(_loadPatterns());
    unawaited(openDay());
    final id = session ?? (state.sessions.isEmpty ? null : state.sessions.last.id);
    return show(id);
  }

  /// The weeks-long patterns: random check-ins of the last 60 days (015 decision 30).
  Future<void> _loadPatterns() async {
    final now = state.now > 0 ? state.now : DateTime.now().millisecondsSinceEpoch / 1000;
    final (error, reply) = await _command({'type': 'patterns', 'since': now - 60 * 86400});
    if (error == null) {
      state = state.copyWith(patterns: () => Patterns.of(reply));
      _notify();
    }
  }

  /// The knowledge base, for Learn and "What you're seeing" (015 decision 21).
  Future<void> _loadNotes() async {
    final (error, reply) = await _command({'type': 'notes'});
    if (error == null) {
      state = state.copyWith(notes: notesOf(reply));
      _notify();
    }
  }

  Future<void> _refreshModel() async {
    final (error, reply) = await _command({'type': 'model'});
    if (error == null) {
      state = state.copyWith(model: () => ModelStatus.of(reply));
      _notify();
    }
  }

  /// Poll the chat model's status each second while first run or settings show it.
  void watchModel(bool on) {
    _modelPoll?.cancel();
    _modelPoll = null;
    if (!on || _stopped) return;
    unawaited(_refreshModel());
    _modelPoll = _every(const Duration(seconds: 1), () => unawaited(_refreshModel()));
  }

  /// Start the model download in the engine; it carries on in the background (decision 25).
  Future<String?> fetchModel({bool small = false}) async {
    final (error, _) = await _command({'type': 'model_fetch', 'small': small});
    if (error == null) unawaited(_refreshModel());
    return error;
  }

  /// Chat with one of the models in the models folder (decision 26).
  Future<String?> useModel(String file) async {
    final (error, _) = await _command({'type': 'model_use', 'file': file});
    if (error == null) unawaited(_refreshModel());
    return error;
  }

  /// The soft tone with a change prompt; the switch shows what the engine confirmed.
  Future<String?> setTone(bool on) async {
    final (error, reply) = await _command({'type': 'tone', 'on': on});
    if (error == null && reply['tone'] is bool) {
      state = state.copyWith(tone: reply['tone'] as bool);
      _notify();
    }
    return error;
  }

  /// Ring the tone once: Try it marks each change of block with it.
  Future<String?> chime() async => (await _command({'type': 'chime'})).$1;

  /// Try it's slow breathing: `breathe_measure` (try_it_logic.dart's `breatheCommand`), answered
  /// with a `breathe` message holding the swing of each phase.
  Future<(String?, Map<String, dynamic>)> breathe(Map<String, Object?> body) => _command(body, ok: 'breathe');

  /// Export everything in plain form: the reason it failed, or the folder it went to.
  Future<(String?, String?)> export() async {
    final (error, reply) = await _command({'type': 'export'});
    return (error, error == null ? reply['folder'] as String? : null);
  }

  /// Delete everything (decision 5): the engine stops and removes it all, then the window goes.
  Future<String?> forget() async {
    final (error, _) = await _command({'type': 'forget'});
    if (error == null) {
      state = state.copyWith(forgetting: true);
      _notify();
    }
    return error;
  }

  void finishFirstRun() {
    _firstRun.write();
    firstRun = false;
    _notify();
  }

  void showFirstRun() {
    firstRun = true;
    _notify();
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
    _modelPoll?.cancel();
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
