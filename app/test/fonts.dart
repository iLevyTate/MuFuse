// Loads the bundled IBM Plex fonts into the test engine, so layout tests measure text as the app
// draws it (flutter_test otherwise draws every glyph as a square, much wider than Plex).

import 'dart:io';

import 'package:flutter/services.dart';

bool _loaded = false;

Future<void> loadFonts() async {
  if (_loaded) return;
  for (final (family, files) in [
    ('IBM Plex Sans', ['Regular', 'Medium', 'SemiBold']),
    ('IBM Plex Mono', ['Regular', 'Medium']),
  ]) {
    final loader = FontLoader(family);
    for (final f in files) {
      final name = family.replaceAll(' ', ''); // IBMPlexSans-Regular.ttf
      final bytes = File('assets/fonts/$name-$f.ttf').readAsBytesSync();
      loader.addFont(Future.value(ByteData.sublistView(Uint8List.fromList(bytes))));
    }
    await loader.load();
  }
  await _loadIcons();
  _loaded = true;
}

/// The Material icons (the gear, a close cross) from the Flutter SDK, when it can be found, so
/// screenshots show them instead of boxes. Layout does not depend on it.
Future<void> _loadIcons() async {
  final root = Platform.environment['FLUTTER_ROOT'];
  final candidates = [
    if (root != null) '$root/bin/cache/artifacts/material_fonts/materialicons-regular.otf',
    // flutter_tester sits in bin/cache/artifacts/engine/<platform>/
    '${File(Platform.resolvedExecutable).parent.parent.parent.path}/material_fonts/materialicons-regular.otf',
  ];
  for (final path in candidates) {
    final file = File(path);
    if (file.existsSync()) {
      final loader = FontLoader('MaterialIcons')..addFont(Future.value(ByteData.sublistView(file.readAsBytesSync())));
      await loader.load();
      return;
    }
  }
}
