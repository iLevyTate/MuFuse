// First run (015 decision 33), in the monitor window: welcome and "not an official Muse
// application" → privacy → the chat model (download or skip) → find the headband → Fit. Shown
// while `first_run_done` is missing from the folder of serve.json; written when it is finished or
// skipped. Delete everything removes that folder too, so first run comes back after it.

import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';

import 'monitor_paint.dart';
import 'monitor_parts.dart';
import 'monitor_settings.dart';
import 'monitor_state.dart';
import 'serve_file.dart';
import 'theme.dart';

enum FirstRunStep { welcome, privacy, model, headband }

const welcomeText = 'MuFuse describes your own headband signals against your own usual. It is not a medical '
    'device and not an official Muse application.';

const headbandText = 'Turn the headband on. Close the Muse app on your phone: only one device can connect.';

/// "For the journaling chat MuFuse needs its local language model, about 2.5 GB".
String modelNeed(ModelStatus m) => 'For the journaling chat MuFuse needs its local language model, about ${m.offerGb} GB.';

class FirstRunPage extends StatefulWidget {
  const FirstRunPage({super.key, required this.state, required this.actions, this.connected = true, this.initial = FirstRunStep.welcome});
  final MonitorState state;
  final MonitorActions actions;
  final bool connected;
  final FirstRunStep initial;

  @override
  State<FirstRunPage> createState() => _FirstRunPageState();
}

class _FirstRunPageState extends State<FirstRunPage> {
  late FirstRunStep _step = widget.initial;
  String? _fetchError;

  @override
  void initState() {
    super.initState();
    if (_step == FirstRunStep.model) widget.actions.watchModel?.call(true);
  }

  @override
  void dispose() {
    if (_step == FirstRunStep.model) widget.actions.watchModel?.call(false);
    super.dispose();
  }

  void _go(FirstRunStep step) {
    if (_step == FirstRunStep.model) widget.actions.watchModel?.call(false);
    setState(() => _step = step);
    if (step == FirstRunStep.model) widget.actions.watchModel?.call(true);
  }

  void _next() => _step == FirstRunStep.headband ? _finish() : _go(FirstRunStep.values[_step.index + 1]);

  void _finish() => widget.actions.finishFirstRun?.call();

  Future<void> _download() async {
    final error = await widget.actions.fetchModel?.call(small: false);
    if (mounted) setState(() => _fetchError = error);
  }

  @override
  Widget build(BuildContext context) {
    final (title, body) = switch (_step) {
      FirstRunStep.welcome => ('Welcome to MuFuse.', _welcome()),
      FirstRunStep.privacy => ('What stays on this computer.', _privacy()),
      FirstRunStep.model => ('The chat model.', _model()),
      FirstRunStep.headband => ('Find the headband.', _headband()),
    };
    final last = _step == FirstRunStep.headband;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 680, maxHeight: 560),
        child: MCard(
          key: Key('first-run-${_step.name}'),
          padding: const EdgeInsets.fromLTRB(32, 28, 32, 24),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Expanded(child: Cap('First run · ${_step.index + 1} of ${FirstRunStep.values.length}')),
              for (final s in FirstRunStep.values) ...[
                const SizedBox(width: 6),
                Container(
                  width: 18,
                  height: 4,
                  decoration: BoxDecoration(
                    color: s.index <= _step.index ? alphaColour : paper(.12),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ],
            ]),
            const SizedBox(height: 14),
            Text(title, key: const Key('first-run-title'), style: const TextStyle(fontSize: 27, letterSpacing: -.3, height: 1.25)),
            const SizedBox(height: 14),
            Expanded(child: SingleChildScrollView(child: body)),
            const SizedBox(height: 14),
            Row(children: [
              MButton('Skip setup', key: const Key('first-run-skip'), ghost: true, onPressed: _finish),
              const Spacer(),
              if (_step != FirstRunStep.welcome) ...[
                MButton('Back', ghost: true, onPressed: () => _go(FirstRunStep.values[_step.index - 1])),
                const SizedBox(width: 10),
              ],
              MButton(last ? 'Go to Fit' : 'Next', key: const Key('first-run-next'), filled: true, onPressed: _next),
            ]),
          ]),
        ),
      ),
    );
  }

  Widget _welcome() => const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(welcomeText, key: Key('welcome'), style: TextStyle(fontSize: 16, height: 1.6, color: inkBody)),
        SizedBox(height: 14),
        Text(
          'It works with the Muse S Athena headband. MuFuse is an independent open-source project and is not '
          'affiliated with, endorsed by, or sponsored by InteraXon Inc. Muse is a trademark of InteraXon Inc.',
          style: smallCaption,
        ),
      ]);

  Widget _privacy() {
    Widget point(String head, String text) => Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Padding(padding: EdgeInsets.only(top: 6), child: GlyphMark(Glyph.dot, colour: inkSoft, size: 6)),
            const SizedBox(width: 12),
            Expanded(
              child: Text.rich(
                TextSpan(children: [TextSpan(text: '$head ', style: const TextStyle(color: ink, fontWeight: FontWeight.w500)), TextSpan(text: text)]),
                style: const TextStyle(fontSize: 14, height: 1.55, color: inkBody),
              ),
            ),
          ]),
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      point('What is kept.', 'The recordings of your sessions, your check-ins, marks, journal and chats, and your usual range.'),
      point(
        'Encrypted on this Windows account.',
        'The key sits in this account\'s credential store, so another account or another computer cannot read it.',
      ),
      point('Delete everything.', 'One action in Settings removes all of it, and the key, at once.'),
      point('Nothing leaves the computer.', 'The only download is the chat model, and only if you choose it.'),
    ]);
  }

  Widget _model() {
    final m = widget.state.model;
    if (m == null) {
      return Text(widget.connected ? 'Asking the engine…' : 'Waiting for the engine to start…', style: muted);
    }
    final progress = m.progress;
    final error = m.error ?? _fetchError;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(modelNeed(m), key: const Key('model-need'), style: const TextStyle(fontSize: 16, height: 1.6, color: inkBody)),
      const SizedBox(height: 8),
      Text(
        '${m.offerName} · ${m.licence}. It runs on this computer, and what you write to it stays here. '
        'Skipping is fine: chat then answers from its notes, and Settings offers the download later.',
        style: smallCaption,
      ),
      const SizedBox(height: 18),
      if (m.installed != null)
        Row(children: [
          const GlyphMark(Glyph.tick, colour: scopeGreen, size: 11),
          const SizedBox(width: 8),
          Expanded(child: Text('Installed: ${m.installed}', key: const Key('model-done'), style: const TextStyle(fontSize: 13.5))),
        ])
      else if (m.fetching) ...[
        ThinBar(progress ?? 0),
        const SizedBox(height: 6),
        Text(
          progress == null ? 'Starting the download…' : '${m.progressText} · it carries on while you continue',
          key: const Key('model-progress'),
          style: smallCaption,
        ),
      ] else ...[
        if (error != null) ...[
          Text('The download stopped: $error', key: const Key('model-error'), style: const TextStyle(fontSize: 13, color: inkSoft)),
          const SizedBox(height: 10),
        ],
        Row(children: [
          MButton(error == null ? 'Download' : 'Try again', key: const Key('model-download'), filled: true, onPressed: () => unawaited(_download())),
          const SizedBox(width: 10),
          MButton('Skip', key: const Key('model-skip'), ghost: true, onPressed: () => _go(FirstRunStep.headband)),
        ]),
      ],
    ]);
  }

  Widget _headband() {
    final s = widget.state;
    final (text, colour) = !widget.connected
        ? ('Starting the engine…', inkFaint)
        : s.link == 'streaming'
            ? ('Headband connected', scopeGreen)
            : ('Looking for the headband${s.link.isEmpty ? '' : ' · ${s.link}'}', fairAmber);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text(headbandText, key: Key('headband'), style: TextStyle(fontSize: 16, height: 1.6, color: inkBody)),
      const SizedBox(height: 18),
      Row(children: [StatusPill(text, key: const Key('link-state'), dot: colour, glow: colour == scopeGreen)]),
      const SizedBox(height: 14),
      const Text('Next, Fit shows each sensor and how to get a good reading.', style: smallCaption),
    ]);
  }
}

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
