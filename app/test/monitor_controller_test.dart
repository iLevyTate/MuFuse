import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mufuse_strip/src/controller.dart';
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

  test('without an engine, commands say so', () async {
    final lone = MonitorController(find: () async => null, every: (p, t) => FakeTimer(p, t));
    expect(await lone.mark('moment'), 'not connected');
    lone.dispose();
  });
}
