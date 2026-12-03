import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mufuse_strip/src/engine_launcher.dart';

void main() {
  late Directory dir;
  late String app; // the installed app's folder
  late String serveFile;
  late List<(String, List<String>)> started;
  late Set<int> alive;
  var clock = DateTime(2026, 11, 29, 12);

  setUp(() {
    dir = Directory.systemTemp.createTempSync('launcher');
    app = '${dir.path}${Platform.pathSeparator}app';
    Directory(app).createSync();
    serveFile = '${dir.path}${Platform.pathSeparator}state${Platform.pathSeparator}serve.json';
    started = [];
    alive = {};
    clock = DateTime(2026, 11, 29, 12);
  });

  tearDown(() => dir.deleteSync(recursive: true));

  EngineLauncher launcher({bool fails = false}) => EngineLauncher(
        executable: '$app${Platform.pathSeparator}mufuse_strip.exe',
        serveFile: serveFile,
        alive: (pid) async => alive.contains(pid),
        start: (exe, args) async {
          if (fails) throw const ProcessException('mufuse-engine.exe', [], 'no such file');
          started.add((exe, args));
        },
        now: () => clock,
        appPid: 4321,
      );

  void bundle() => File('$app/engine/mufuse-engine.exe').createSync(recursive: true);

  void serving(int pid) => File(serveFile)
    ..createSync(recursive: true)
    ..writeAsStringSync('{"v": 1, "port": 5, "token": "t", "pid": $pid}');

  test('in development, with no engine bundled beside the app, it does nothing', () async {
    expect(await launcher().ensure(), LaunchOutcome.development);
    expect(started, isEmpty);
  });

  test('a running engine is left alone', () async {
    bundle();
    serving(42);
    alive.add(42);
    expect(await launcher().ensure(), LaunchOutcome.running);
    expect(started, isEmpty);
  });

  test('with none running, the bundled engine is started with serve, once per app start', () async {
    bundle();
    serving(42); // left behind by an engine that has gone
    final l = launcher();
    expect(await l.ensure(), LaunchOutcome.started);
    expect(started.single.$1, endsWith('engine${Platform.pathSeparator}mufuse-engine.exe'));
    expect(started.single.$2, ['serve', '--parent-pid', '4321']);
    expect(await l.ensure(), LaunchOutcome.alreadyTried);
    expect(started, hasLength(1));
  });

  test('a start by the other window in the last minute is not repeated', () async {
    bundle();
    expect(await launcher().ensure(), LaunchOutcome.started);
    clock = clock.add(const Duration(seconds: 20));
    expect(await launcher().ensure(), LaunchOutcome.recentlyStarted);
    clock = clock.add(const Duration(seconds: 61));
    expect(await launcher().ensure(), LaunchOutcome.started);
    expect(started, hasLength(2));
  });

  test('Start in the strip (045) starts it again, even just after a start', () async {
    bundle();
    final l = launcher();
    expect(await l.ensure(), LaunchOutcome.started);
    clock = clock.add(const Duration(seconds: 5));
    expect(await l.ensure(force: true), LaunchOutcome.started);
    expect(started, hasLength(2));
    alive.add(42);
    serving(42);
    expect(await l.ensure(force: true), LaunchOutcome.running); // never a second engine
  });

  test('Start is offered only where an engine is bundled', () {
    expect(launcher().canStart, isFalse);
    bundle();
    expect(launcher().canStart, isTrue);
  });

  test('a start that fails says so and is not tried again', () async {
    bundle();
    final l = launcher(fails: true);
    expect(await l.ensure(), LaunchOutcome.failed);
    expect(await l.ensure(), LaunchOutcome.alreadyTried);
  });

  test('the pid is read from serve.json, and nothing else counts as one', () {
    expect(servePid('{"v": 1, "port": 5, "token": "t", "pid": 7}'), 7);
    expect(servePid('{"v": 1, "port": 5, "token": "t"}'), isNull);
    expect(servePid('not json'), isNull);
  });
}
