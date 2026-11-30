import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mufuse_strip/src/controller.dart';
import 'package:mufuse_strip/src/first_run.dart';
import 'package:mufuse_strip/src/monitor_controller.dart';
import 'package:mufuse_strip/src/serve_file.dart';

import 'examples.dart';

class FakeLink implements EngineLink {
  final events$ = StreamController<Map<String, dynamic>>();
  final sent = <Map<String, Object?>>[];
  final replies = <String, Map<String, dynamic>>{};
  bool closed = false;

  @override
  Stream<Map<String, dynamic>> events() => events$.stream;

  @override
  Future<Map<String, dynamic>> command(Map<String, Object?> body) async {
    sent.add(body);
    return replies['${body['type']}'] ?? {'v': 1, 'type': 'ok', 't': 1700000050.0};
  }

  @override
  void close() => closed = true;

  List<Object?> get leases => [for (final b in sent) if (b['type'] == 'monitor') b['on']];
}

/// A timer the test fires by hand.
class FakeTimer implements Timer {
  FakeTimer(this.period, this.fire);
  final Duration period;
  final void Function() fire;
  bool cancelled = false;
  @override
  void cancel() => cancelled = true;
  @override
  bool get isActive => !cancelled;
  @override
  int get tick => 0;
}

void main() {
  late FakeLink link;
  late List<FakeTimer> timers;
  late MonitorController c;

  setUp(() {
    link = FakeLink();
    timers = [];
    c = MonitorController(
      find: () async => const ServeInfo(port: 1, token: 't', version: 1),
      connect: (_) => link,
      every: (period, tick) {
        final t = FakeTimer(period, tick);
        timers.add(t);
        return t;
      },
    );
  });

  Future<void> settle() => Future<void>.delayed(Duration.zero);

  test('opening asks for the monitor stream and renews the lease about every 10 s', () async {
    unawaited(c.run());
    await settle();
    expect(link.leases, [true]);
    final lease = timers.firstWhere((t) => t.period == const Duration(seconds: 10));
    lease.fire();
    lease.fire();
    await settle();
    expect(link.leases, [true, true, true]);
    c.dispose();
  });

  test('closing turns the stream off and stops renewing', () async {
    unawaited(c.run());
    await settle();
    await c.close();
    expect(link.leases.last, false);
    expect(timers.every((t) => t.cancelled), isTrue);
    expect(link.closed, isTrue);
    c.dispose();
  });

  test('dispose turns the stream off too', () async {
    unawaited(c.run());
    await settle();
    c.dispose();
    await settle();
    expect(link.leases.last, false);
  });

  test('messages are reduced into the state', () async {
    unawaited(c.run());
    await settle();
    link.events$.add(example('monitor_raw'));
    link.events$.add(example('monitor_second'));
    await settle();
    expect(c.engineRunning, isTrue);
    expect(c.state.eeg.t, hasLength(32));
    expect(c.state.seconds, hasLength(1));
    c.dispose();
  });

  test('the current session is fetched for the timeline, and again each minute', () async {
    link.replies['lookback'] = {'v': 1, 'type': 'ok', 'lookback': example('lookback')};
    unawaited(c.run());
    await settle();
    await settle();
    expect(c.state.current?.id, 9);
    final minute = timers.firstWhere((t) => t.period == const Duration(minutes: 1));
    minute.fire();
    await settle();
    expect(link.sent.where((b) => b['type'] == 'lookback'), hasLength(2));
    c.dispose();
  });

  test('a mark is sent with its label and kept at the engine time', () async {
    unawaited(c.run());
    await settle();
    expect(await c.mark("doesn't match how I feel"), isNull);
    expect(link.sent.last, {'type': 'mark', 'label': "doesn't match how I feel"});
    expect(c.state.marks.single.t, 1700000050.0);
    c.dispose();
  });

  test('look back lists the sessions and shows the latest, then the one before', () async {
    link.replies['sessions'] = {
      'v': 1,
      'type': 'ok',
      'sessions': [
        {'id': 8, 'started': 1699990000.0, 'ended': 1699993000.0},
        {'id': 9, 'started': 1700000000.0, 'ended': null},
      ],
    };
    link.replies['lookback'] = {'v': 1, 'type': 'ok', 'lookback': example('lookback')};
    unawaited(c.run());
    await settle();
    await c.openLookback();
    expect(c.state.sessions.map((r) => r.id), [8, 9]);
    expect(c.state.shown?.id, 9);
    expect(link.sent.last, {'type': 'lookback', 'session': 9});
    await c.previousSession();
    expect(link.sent.last, {'type': 'lookback', 'session': 8});
    c.dispose();
  });

  test('look back also asks for today; a day is asked for by its date', () async {
    link.replies['sessions'] = {'v': 1, 'type': 'ok', 'sessions': <Object?>[]};
    link.replies['day'] = {'v': 1, 'type': 'ok', 'day': example('day')};
    unawaited(c.run());
    await settle();
    await c.openLookback();
    await settle();
    expect(link.sent, anyElement(equals({'type': 'day'})));
    expect(c.state.day?.date, '2023-11-14');
    expect(await c.openDay('2023-11-13'), isNull);
    expect(link.sent.last, {'type': 'day', 'date': '2023-11-13'});
    c.dispose();
  });

  test('a note is sent with its tags; the crisis reply comes back, and the day shown is fetched again', () async {
    link.replies['day'] = {'v': 1, 'type': 'ok', 'day': example('day')};
    link.replies['journal_add'] = {'v': 1, 'type': 'ok', 't': 1700000050.0, 'crisis': 'call or text 988'};
    unawaited(c.run());
    await settle();
    await c.openDay();
    expect(await c.writeNote('a hard day', ['worry']), (null, 'call or text 988'));
    expect(link.sent.where((b) => b['type'] == 'journal_add').single, {'type': 'journal_add', 'text': 'a hard day', 'tags': ['worry']});
    await settle();
    expect(link.sent.last, {'type': 'day', 'date': '2023-11-14'});
    link.replies['journal_add'] = {'v': 1, 'type': 'error', 'error': 'a note needs words'};
    expect(await c.writeNote(' ', []), ('a note needs words', null));
    c.dispose();
  });

  test('without an engine, commands say so', () async {
    final lone = MonitorController(find: () async => null, every: (p, t) => FakeTimer(p, t));
    expect(await lone.mark('moment'), 'not connected');
    lone.dispose();
  });

  group('learn, settings and first run', moreTests);
}

void moreTests() {
  late FakeLink link;
  late List<FakeTimer> timers;
  late MonitorController c;
  late Directory dir;
  var gone = 0;

  setUp(() {
    link = FakeLink();
    timers = [];
    gone = 0;
    dir = Directory.systemTemp.createTempSync('monitor');
    c = MonitorController(
      find: () async => const ServeInfo(port: 1, token: 't', version: 1),
      connect: (_) => link,
      every: (period, tick) {
        final t = FakeTimer(period, tick);
        timers.add(t);
        return t;
      },
      marker: FirstRunMarker('${dir.path}/first_run_done'),
      onForgotten: () => gone++,
      retry: const Duration(milliseconds: 1),
    );
  });

  tearDown(() => dir.deleteSync(recursive: true));

  Future<void> settle() => Future<void>.delayed(Duration.zero);

  test('the knowledge base is fetched once connected', () async {
    link.replies['notes'] = {...example('notes'), 'type': 'ok'};
    unawaited(c.run());
    await settle();
    await settle();
    expect(c.state.notes.map((n) => n.id), contains('alpha'));
    expect(link.sent.where((b) => b['type'] == 'notes'), hasLength(1));
    c.dispose();
  });

  test('look back also asks for the patterns of the last 60 days', () async {
    link.replies['patterns'] = {...example('patterns'), 'type': 'ok'};
    unawaited(c.run());
    await settle();
    link.events$.add({...example('status'), 't': 1700000000.0});
    await settle();
    await c.openLookback();
    final asked = link.sent.firstWhere((b) => b['type'] == 'patterns');
    expect(asked['since'], 1700000000.0 - 60 * 86400);
    expect(c.state.patterns!.rows.single.answer, 'worry');
    c.dispose();
  });

  test('the model status is polled each second while a page watches it, and no longer', () async {
    link.replies['model'] = {...example('model'), 'type': 'ok'};
    unawaited(c.run());
    await settle();
    c.watchModel(true);
    await settle();
    expect(c.state.model!.progressText, '1.0 of 2.7 GB');
    final poll = timers.lastWhere((t) => t.period == const Duration(seconds: 1));
    poll.fire();
    poll.fire();
    await settle();
    expect(link.sent.where((b) => b['type'] == 'model'), hasLength(3));
    c.watchModel(false);
    expect(poll.cancelled, isTrue);
    expect(await c.fetchModel(), isNull);
    expect(link.sent.where((b) => b['type'] == 'model_fetch').single, {'type': 'model_fetch', 'small': false});
    expect(await c.useModel('mine.gguf'), isNull);
    expect(link.sent.where((b) => b['type'] == 'model_use').single, {'type': 'model_use', 'file': 'mine.gguf'});
    c.dispose();
  });

  test('the tone switch, the chime and export go to the engine', () async {
    link.replies['tone'] = {'v': 1, 'type': 'ok', 'tone': false};
    link.replies['export'] = {...example('export'), 'type': 'ok'};
    unawaited(c.run());
    await settle();
    expect(await c.setTone(false), isNull);
    expect(link.sent.last, {'type': 'tone', 'on': false});
    expect(c.state.tone, isFalse);
    expect(await c.chime(), isNull);
    expect(link.sent.last, {'type': 'chime'});
    final (error, folder) = await c.export();
    expect(error, isNull);
    expect(folder, endsWith('MuFuse export 2023-11-14 22-15'));
    c.dispose();
  });

  test("slow breathing asks the engine for the swing per phase; its 'breathe' reply is no error", () async {
    link.replies['breathe_measure'] = example('breathe');
    unawaited(c.run());
    await settle();
    final body = {
      'type': 'breathe_measure',
      'rate': 6.0,
      'phases': [
        {'name': 'before', 'start': 1.0, 'end': 61.0},
      ],
    };
    final (error, reply) = await c.breathe(body);
    expect(error, isNull);
    expect(c.lastError, isNull);
    expect(link.sent.last, body);
    expect(reply['type'], 'breathe');
    link.replies['breathe_measure'] = {'v': 1, 'type': 'error', 'error': 'unknown command'};
    expect((await c.breathe(body)).$1, 'unknown command');
    c.dispose();
  });

  test('first run shows until it is finished, then the marker keeps it away', () async {
    expect(c.firstRun, isTrue);
    c.finishFirstRun();
    expect(c.firstRun, isFalse);
    expect(File('${dir.path}/first_run_done').existsSync(), isTrue);
    expect(FirstRunMarker('${dir.path}/first_run_done').done, isTrue);
    c.showFirstRun();
    expect(c.firstRun, isTrue);
    c.dispose();
  });

  test('Delete everything: the engine is asked, and the window goes once the engine has', () async {
    unawaited(c.run());
    await settle();
    expect(await c.forget(), isNull);
    expect(link.sent.last, {'type': 'forget'});
    expect(c.state.forgetting, isTrue);
    expect(gone, 0);
    await link.events$.close(); // the engine stops
    await settle();
    await settle();
    expect(gone, 1);
    c.dispose();
  });
}
