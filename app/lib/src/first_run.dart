// First run (015 decision 33), in the monitor window: welcome and "not an official Muse
// application" → privacy → the chat model (download or skip) → find the headband → Fit. Shown
// while `first_run_done` is missing from the folder of serve.json; written when it is finished or
// skipped. Delete everything removes that folder too, so first run comes back after it.

import 'dart:io';

import 'serve_file.dart';

/// The marker file that says first run is over.
class FirstRunMarker {
  FirstRunMarker([String? path]) : path = path ?? firstRunPath(os: Platform.operatingSystem, env: Platform.environment);

  final String path;

  bool get done => File(path).existsSync();

  void write() {
    try {
      File(path)
        ..parent.createSync(recursive: true)
        ..writeAsStringSync('first run finished ${DateTime.now().toIso8601String()}\n');
    } on FileSystemException {
      // Nowhere to write: first run shows again next time, which does no harm.
    }
  }
}

/// `first_run_done` beside serve.json, in the engine's state folder.
String firstRunPath({required String os, required Map<String, String> env}) {
  final serve = serveFilePath(os: os, env: env);
  final cut = serve.lastIndexOf(RegExp(r'[\\/]'));
  return cut < 0 ? 'first_run_done' : '${serve.substring(0, cut + 1)}first_run_done';
}
