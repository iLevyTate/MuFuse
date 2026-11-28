// Loads the bundled IBM Plex fonts into the test engine, so layout tests measure text as the app
// draws it (flutter_test otherwise draws every glyph as a square, much wider than Plex).

import 'dart:io';
import 'dart:typed_data';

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
  _loaded = true;
}
