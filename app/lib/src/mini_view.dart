// What the small pill shows (040): the session clock, the activity line, or both. The choice is
// the wearer's and is kept in `mini_view` beside serve.json, like `first_run_done`.

import 'dart:io';

import 'serve_file.dart';

enum MiniView { time, line, both }

/// The view after `view`, round again: what a right-click on the pill shows (043).
MiniView nextMiniView(MiniView view) => MiniView.values[(view.index + 1) % MiniView.values.length];

/// The pill's width in points for each view: the window is asked for it when the strip is made small.
double miniWidthFor(MiniView view) => switch (view) {
  MiniView.time => 168.0,
  MiniView.line => 214.0,
  MiniView.both => 318.0,
};

/// Where the choice is kept; a file in the app, a fake in tests.
abstract class MiniViewStore {
  MiniView load();
  void save(MiniView view);
}

class FileMiniViewStore implements MiniViewStore {
  FileMiniViewStore([String? path]) : _path = path ?? miniViewPath(os: Platform.operatingSystem, env: Platform.environment);
  final String _path;

  @override
  MiniView load() {
    try {
      final name = File(_path).readAsStringSync().trim();
      return MiniView.values.firstWhere((v) => v.name == name, orElse: () => MiniView.time);
    } on FileSystemException {
      return MiniView.time; // never chosen, or nowhere to read: the clock, as before
    }
  }

  @override
  void save(MiniView view) {
    try {
      File(_path)
        ..parent.createSync(recursive: true)
        ..writeAsStringSync(view.name);
    } on FileSystemException {
      // nowhere to write: the choice lasts until the strip closes, which does no harm
    }
  }
}

/// `mini_view` beside serve.json, in the engine's state folder.
String miniViewPath({required String os, required Map<String, String> env}) {
  final serve = serveFilePath(os: os, env: env);
  final cut = serve.lastIndexOf(RegExp(r'[\\/]'));
  return cut < 0 ? 'mini_view' : '${serve.substring(0, cut + 1)}mini_view';
}
