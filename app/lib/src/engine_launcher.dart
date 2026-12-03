// Starting the engine (015 decision 31): the installed app carries the engine as a folder beside
// itself (`engine/mufuse-engine.exe`, PyInstaller one-folder). When serve.json names no engine that
// is still running, the strip or the monitor window starts it, detached and without a window, with
// `serve` (the hotkey keeps its default). One try per app start; a start by the other window in
// the last minute is not repeated. In development nothing is bundled, and nothing is started.

import 'dart:convert';
import 'dart:io';

import 'serve_file.dart';

enum LaunchOutcome { running, started, development, alreadyTried, recentlyStarted, failed }

typedef IsAlive = Future<bool> Function(int pid);
typedef StartEngine = Future<void> Function(String exe, List<String> args);

/// The pid in serve.json, or null when there is none.
int? servePid(String text) {
  try {
    final raw = jsonDecode(text);
    return raw is Map && raw['pid'] is int ? raw['pid'] as int : null;
  } on FormatException {
    return null;
  }
}

/// Whether process `pid` still runs: `tasklist` on Windows, `kill -0` elsewhere.
Future<bool> processAlive(int pid) async {
  try {
    if (Platform.isWindows) {
      final r = await Process.run('tasklist', ['/FI', 'PID eq $pid', '/NH', '/FO', 'CSV']);
      return '${r.stdout}'.contains('"$pid"');
    }
    return (await Process.run('kill', ['-0', '$pid'])).exitCode == 0;
  } on ProcessException {
    return false;
  }
}

Future<void> _startDetached(String exe, List<String> args) async {
  // Detached: no console window, and the engine outlives the window that started it.
  await Process.start(exe, args, mode: ProcessStartMode.detached, workingDirectory: File(exe).parent.path);
}

class EngineLauncher {
  EngineLauncher({String? executable, String? serveFile, IsAlive? alive, StartEngine? start, DateTime Function()? now, int? appPid})
      : _executable = executable ?? Platform.resolvedExecutable,
        _pid = appPid ?? pid,
        _serveFile = serveFile ?? serveFilePath(os: Platform.operatingSystem, env: Platform.environment),
        _alive = alive ?? processAlive,
        _start = start ?? _startDetached,
        _now = now ?? DateTime.now;

  final String _executable;
  final int _pid;
  final String _serveFile;
  final IsAlive _alive;
  final StartEngine _start;
  final DateTime Function() _now;
  bool _tried = false;

  static const recent = Duration(seconds: 60);

  String get _sep => Platform.pathSeparator;

  /// Where the installer puts the engine: `engine/mufuse-engine.exe` beside the app.
  String get bundled => '${File(_executable).parent.path}${_sep}engine${_sep}mufuse-engine.exe';

  File get _startedFile => File('${File(_serveFile).parent.path}${_sep}engine_started');

  /// Whether there is an engine to start: the strip offers Start only then (045).
  bool get canStart => File(bundled).existsSync();

  /// Start the bundled engine unless one is running; at most once per app start. `force` is the
  /// strip's Start button (045): again, and even just after another start.
  Future<LaunchOutcome> ensure({bool force = false}) async {
    if (_tried && !force) return LaunchOutcome.alreadyTried;
    _tried = true;
    final serve = File(_serveFile);
    if (serve.existsSync()) {
      final pid = servePid(serve.readAsStringSync());
      if (pid != null && await _alive(pid)) return LaunchOutcome.running;
    }
    if (!File(bundled).existsSync()) return LaunchOutcome.development;
    if (!force && _startedRecently()) return LaunchOutcome.recentlyStarted;
    try {
      _startedFile
        ..parent.createSync(recursive: true)
        ..writeAsStringSync(_now().toIso8601String());
      // The engine stops by itself once the app that started it has gone (015 decision 31).
      await _start(bundled, ['serve', '--parent-pid', '$_pid']);
      return LaunchOutcome.started;
    } on Exception {
      return LaunchOutcome.failed;
    }
  }

  bool _startedRecently() {
    try {
      final at = DateTime.tryParse(_startedFile.readAsStringSync().trim());
      return at != null && _now().difference(at) < recent;
    } on FileSystemException {
      return false;
    }
  }
}
