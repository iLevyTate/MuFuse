// Keeps the strip connected to the engine: finds serve.json, follows the events, retries.

import 'dart:async';

import 'package:flutter/foundation.dart';

import 'client.dart';
import 'mini_view.dart';
import 'serve_file.dart';
import 'strip_state.dart';
import 'window_controls.dart';

typedef FindEngine = Future<ServeInfo?> Function();
typedef Connect = EngineLink Function(ServeInfo info);
typedef Notify = Future<void> Function(String text);

/// What the controller needs from a connection; `ServeClient` in the app, a fake in tests.
abstract class EngineLink {
  Stream<Map<String, dynamic>> events();
  Future<Map<String, dynamic>> command(Map<String, Object?> body);
  void close();
}

/// The engine over HTTP (`ServeClient`); the strip and the monitor window both use it.
class ServeClientLink implements EngineLink {
  ServeClientLink(ServeInfo info) : _client = ServeClient(info);
  final ServeClient _client;
  @override
  Stream<Map<String, dynamic>> events() => _client.events();
  @override
  Future<Map<String, dynamic>> command(Map<String, Object?> body) => _client.command(body);
  @override
  void close() => _client.close();
}

class StripController extends ChangeNotifier {
  StripController({FindEngine? find, Connect? connect, this.retry = const Duration(seconds: 3), MiniViewStore? views, Notify? notify})
      : _find = find ?? readServeFile,
        _connect = connect ?? ServeClientLink.new,
        _notify = notify ?? windowNotify,
        _views = views ?? FileMiniViewStore() {
    miniView = _views.load();
  }

  final FindEngine _find;
  final Connect _connect;
  final Notify _notify;
  final MiniViewStore _views;
  final Duration retry;

  StripState state = const StripState();
  bool engineRunning = false;
  String? lastError;
  EngineLink? _link;
  bool _stopped = false;

  /// Runs until `dispose`: connect, follow, and on any failure wait `retry` and start again.
  Future<void> run() async {
    while (!_stopped) {
      final info = await _find();
      if (info != null && !_stopped) {
        final link = _connect(info);
        _link = link;
        try {
          await for (final message in link.events()) {
            if (_stopped) break;
            engineRunning = true;
            // 045: the headband found, off a while, or back: a notification, so it is seen
            if (message['type'] == 'headband') unawaited(_notify('${message['text'] ?? ''}'));
            final before = state.checkin?.id;
            state = reduce(state, message);
            // a new check-in opens the small strip again, so a question is never missed (033)
            if (mini && state.checkin != null && state.checkin!.id != before) mini = false;
            notifyListeners();
          }
        } catch (_) {
          // Refused, reset or gone: the engine is not (or no longer) there.
        } finally {
          link.close();
          _link = null;
        }
      }
      if (_stopped) break;
      engineRunning = false;
      state = const StripState();
      notifyListeners();
      await Future<void>.delayed(retry);
    }
  }

  /// Send a command; null when it went through, else the reason it did not.
  Future<String?> send(Map<String, Object?> body) async => (await _command(body)).$1;

  /// The reason it failed (null when it went through) and the engine's reply.
  Future<(String?, Map<String, dynamic>)> _command(Map<String, Object?> body) async {
    final link = _link;
    if (link == null) return ('not connected', <String, dynamic>{});
    var reply = <String, dynamic>{};
    try {
      reply = await link.command(body);
      lastError = reply['type'] == 'ok' ? null : '${reply['error'] ?? 'refused'}';
    } catch (e) {
      lastError = 'not connected';
    }
    notifyListeners();
    return (lastError, reply);
  }

  /// Whether the strip is made small (033): a floating pill until it is clicked, or a check-in
  /// comes; making it small closes the chat and the note box.
  bool mini = false;

  /// What the pill shows (040): the clock, the activity line or both; kept for next time.
  MiniView miniView = MiniView.time;

  void setMiniView(MiniView view) {
    miniView = view;
    _views.save(view);
    notifyListeners();
  }

  void toggleMini() {
    mini = !mini;
    if (mini) {
      chatOpen = false;
      writing = false;
    }
    notifyListeners();
  }

  /// A card's button (034): the A2UI action, sent to the engine as `a2ui_action`.
  Future<String?> cardAction(Map<String, dynamic> action) => send({'type': 'a2ui_action', 'action': action});

  /// Whether the chat panel is open: the wearer's choice, kept here so the view stays plain.
  bool chatOpen = false;

  void toggleChat() {
    chatOpen = !chatOpen;
    if (chatOpen) writing = false;
    notifyListeners();
  }

  /// Whether the note box is open (019); it and the chat take turns below the bar.
  bool writing = false;

  void toggleWrite() {
    writing = !writing;
    if (writing) chatOpen = false;
    notifyListeners();
  }

  /// Write a note: the reason it failed (null when the engine kept it) and the fixed crisis reply
  /// when the words call for it (007), which the strip shows in full until it is closed.
  Future<(String?, String?)> writeNote(String text, List<String> tags) async {
    final (error, reply) = await _command({'type': 'journal_add', 'text': text, 'tags': tags});
    return (error, error == null ? reply['crisis'] as String? : null);
  }

  /// Ask the engine. The wearer's line shows at once; the answer arrives as a `chat` event.
  Future<String?> ask(String text) async {
    final said = text.trim();
    if (said.isEmpty) return null;
    state = state.withLine(ChatLine(role: 'you', text: said));
    notifyListeners();
    return send({'type': 'ask', 'text': said});
  }

  /// Switch the cloud model on or off; the toggle shows what the engine confirmed.
  Future<String?> setCloud(bool on) async {
    final (error, reply) = await _command({'type': 'cloud', 'on': on});
    if (error == null && reply['cloud'] is bool) {
      state = state.copyWith(cloud: reply['cloud'] as bool);
      notifyListeners();
    }
    return error;
  }

  /// Switch the soft tone with change prompts on or off; the switch shows what the engine confirmed.
  Future<String?> setTone(bool on) async {
    final (error, reply) = await _command({'type': 'tone', 'on': on});
    if (error == null && reply['tone'] is bool) {
      state = state.copyWith(tone: reply['tone'] as bool);
      notifyListeners();
    }
    return error;
  }

  Future<String?> checkIn() => send({'type': 'checkin'});
  /// Mark a moment; once the engine took it, it shows on the horizon at the engine's time.
  Future<String?> mark() async {
    final (error, reply) = await _command({'type': 'mark', 'label': 'moment'});
    if (error == null) {
      state = state.withMark((reply['t'] as num?)?.toDouble() ?? state.now);
      notifyListeners();
    }
    return error;
  }

  Future<String?> snooze() => send({'type': 'snooze'});

  /// The stop button (045): the engine ends the session, saves it and exits.
  Future<String?> stop() => send({'type': 'stop'});

  /// The moon button (040): snooze check-ins, or, while snoozed, resume them.
  Future<String?> toggleSnooze() => send({'type': state.snoozed ? 'unsnooze' : 'snooze'});

  /// "Not now" on a change prompt (ux pass St2): snooze check-ins, then close the panel. The
  /// engine lets the unanswered check-in run out as it would.
  Future<String?> notNow() async {
    final error = await snooze();
    if (error == null) {
      state = state.copyWith(checkin: () => null);
      notifyListeners();
    }
    return error;
  }
  Future<String?> answer(int id, String answer, [String? text]) =>
      send({'type': 'answer', 'id': id, 'answer': answer, 'text': text});

  @override
  void dispose() {
    _stopped = true;
    _link?.close();
    super.dispose();
  }
}
