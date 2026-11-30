// First run (015 decision 33), in the monitor window: welcome and "not an official Muse
// application" → privacy → the chat model (download or not now) → find the headband → Fit. Shown
// while `first_run_done` is missing from the folder of serve.json; written when it is finished or
// skipped. Delete everything removes that folder too, so first run comes back after it.

import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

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

/// What comes next, on the welcome page (ux pass F2).
const welcomeNext = 'Takes about three minutes: the chat model, the headband, then a good fit.';

const headbandText = 'Turn the headband on. Close the Muse app on your phone: only one device can connect.';

/// How long the headband page looks before it offers tips (ux pass F5).
const lookingFor = Duration(seconds: 30);

/// What to check when the headband has not turned up.
const headbandTips = [
  'Is the headband on and charged? Its lights run when it is on.',
  'Is the Muse app on your phone closed? Only one device can connect.',
  'Is Bluetooth on, on this computer?',
];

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
  Timer? _looking; // runs while the headband page looks
  bool _notFound = false; // looked for 30 s and not found

  @override
  void initState() {
    super.initState();
    _entered(_step);
  }

  @override
  void dispose() {
    if (_step == FirstRunStep.model) widget.actions.watchModel?.call(false);
    _looking?.cancel();
    super.dispose();
  }

  void _entered(FirstRunStep step) {
    if (step == FirstRunStep.model) widget.actions.watchModel?.call(true);
    if (step == FirstRunStep.headband) {
      _notFound = false;
      _looking = Timer(lookingFor, () {
        if (mounted) setState(() => _notFound = true);
      });
    }
  }

  void _go(FirstRunStep step) {
    if (_step == FirstRunStep.model) widget.actions.watchModel?.call(false);
    _looking?.cancel();
    setState(() => _step = step);
    _entered(step);
  }

  void _next() => _step == FirstRunStep.headband ? _finish() : _go(FirstRunStep.values[_step.index + 1]);

  void _finish() => widget.actions.finishFirstRun?.call();

  Future<void> _download() async {
    final error = await widget.actions.fetchModel?.call(small: false);
    if (mounted) setState(() => _fetchError = error);
  }

  bool get _found => widget.connected && widget.state.link == 'streaming';

  /// The model page shows its own primary action (Download) until a choice is made.
  bool get _modelChoosing {
    final m = widget.state.model;
    return m != null && m.installed == null && !m.fetching;
  }

  @override
  Widget build(BuildContext context) {
    final (title, body, drawing) = switch (_step) {
      FirstRunStep.welcome => ('Welcome to MuFuse.', _welcome(), Drawing.head),
      FirstRunStep.privacy => ('What stays on this computer.', _privacy(), Drawing.lock),
      FirstRunStep.model => ('The chat model.', _model(), null),
      FirstRunStep.headband => ('Find the headband.', _headband(), Drawing.band),
    };
    final last = _step == FirstRunStep.headband;
    // one amber button a page: Next steps back while the model page offers Download, and the
    // headband page's "Go to Fit" is amber only once the headband is connected (ux pass F4, F5)
    final primary = last ? _found : !(_step == FirstRunStep.model && _modelChoosing);
    final nextLabel = last ? (_found ? 'Go to Fit' : 'Skip to Fit') : 'Next';
    return LayoutBuilder(builder: (context, box) {
      return Center(
        child: ConstrainedBox(
          // as tall as its content (ux pass F1), never under 420 px
          constraints: BoxConstraints(maxWidth: 680, minHeight: 420, maxHeight: math.max(420, box.maxHeight)),
          child: MCard(
            key: Key('first-run-${_step.name}'),
            padding: const EdgeInsets.fromLTRB(32, 28, 32, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Flexible(
                  child: SingleChildScrollView(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      Row(children: [
                        Expanded(child: Cap('First run · ${_step.index + 1} of ${FirstRunStep.values.length}')),
                        for (final s in FirstRunStep.values) ...[
                          const SizedBox(width: 6),
                          Container(
                            width: 18,
                            height: 4,
                            decoration: BoxDecoration(
                              color: s.index <= _step.index ? accent : paper(.12),
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                        ],
                      ]),
                      const SizedBox(height: 14),
                      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                            Text(title, key: const Key('first-run-title'), style: const TextStyle(fontSize: 27, letterSpacing: -.3, height: 1.25)),
                            const SizedBox(height: 14),
                            body,
                          ]),
                        ),
                        if (drawing != null) ...[
                          const SizedBox(width: 28),
                          if (_render[drawing] case final asset?)
                            // the owner's renders (020): the band at three-quarters, and from the front
                            Image.asset(asset, key: Key('drawing-${drawing.name}'), width: 150, height: 150, filterQuality: FilterQuality.medium)
                          else
                            CustomPaint(key: Key('drawing-${drawing.name}'), size: const Size(112, 112), painter: DrawingPainter(drawing)),
                        ],
                      ]),
                    ]),
                  ),
                ),
                const SizedBox(height: 24),
                Row(children: [
                  MButton('Skip setup', key: const Key('first-run-skip'), ghost: true, onPressed: _finish),
                  const Spacer(),
                  if (_step != FirstRunStep.welcome) ...[
                    MButton('Back', ghost: true, onPressed: () => _go(FirstRunStep.values[_step.index - 1])),
                    const SizedBox(width: 10),
                  ],
                  MButton(nextLabel, key: const Key('first-run-next'), filled: primary, onPressed: _next),
                ]),
              ],
            ),
          ),
        ),
      );
    });
  }

  Widget _welcome() => const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(welcomeText, key: Key('welcome'), style: TextStyle(fontSize: 16, height: 1.6, color: inkBody)),
        SizedBox(height: 12),
        Text(welcomeNext, key: Key('welcome-next'), style: TextStyle(fontSize: 14, height: 1.5, color: ink)),
        SizedBox(height: 14),
        Text(
          'It works with the Muse S Athena headband. MuFuse is an independent open-source project and is not '
          'affiliated with, endorsed by, or sponsored by InteraXon Inc. Muse is a trademark of InteraXon Inc.',
          style: smallCaption,
        ),
      ]);

  Widget _privacy() {
    // small line icons in ink-soft, not grey dots (ux pass F3)
    Widget point(IconData icon, String head, String text) => Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Padding(padding: const EdgeInsets.only(top: 2), child: Icon(icon, size: 17, color: inkSoft)),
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
      point(Icons.inventory_2_outlined, 'What is kept.', 'The recordings of your sessions, your check-ins, marks, journal and chats, and your usual range.'),
      point(
        Icons.key_outlined,
        'Encrypted on this Windows account.',
        'The key sits in this account\'s credential store, so another account or another computer cannot read it.',
      ),
      point(Icons.delete_outline, 'Delete everything.', 'One action in Settings removes all of it, and the key, at once.'),
      point(Icons.wifi_off_outlined, 'Nothing leaves the computer.', 'The only download is the chat model, and only if you choose it.'),
    ]);
  }

  Widget _model() {
    final m = widget.state.model;
    if (m == null) {
      return WaitLine(widget.connected ? 'Asking the engine…' : 'Waiting for the engine to start…', centre: false);
    }
    final progress = m.progress;
    final error = m.error ?? _fetchError;
    final installed = m.installed;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(modelNeed(m), key: const Key('model-need'), style: const TextStyle(fontSize: 16, height: 1.6, color: inkBody)),
      const SizedBox(height: 12),
      // the friendly name first; the file and its licence on one faint line (ux pass F4)
      Text(m.offerTitle, key: const Key('model-name'), style: const TextStyle(fontSize: 17, color: ink)),
      const SizedBox(height: 2),
      Text('${m.offerName} · ${m.licence}', key: const Key('model-file'), style: const TextStyle(fontFamily: mono, fontSize: minMono, color: caption)),
      const SizedBox(height: 10),
      const Text(
        'It runs on this computer, and what you write to it stays here. Not now is fine: chat then answers from its '
        'notes, and Settings offers the download later.',
        style: smallCaption,
      ),
      const SizedBox(height: 18),
      if (installed != null)
        Row(children: [
          const GlyphMark(Glyph.tick, colour: scopeGreen, size: 11),
          const SizedBox(width: 8),
          Expanded(child: Text('Installed: ${modelName(installed)}', key: const Key('model-done'), style: const TextStyle(fontSize: 13.5))),
        ])
      else if (m.fetching) ...[
        ThinBar(progress ?? 0),
        const SizedBox(height: 6),
        Text(
          progress == null ? 'Starting the download…' : '${m.progressText} · keeps going while you continue',
          key: const Key('model-progress'),
          style: smallCaption,
        ),
      ] else ...[
        if (error != null) ...[
          Text('The download stopped: $error', key: const Key('model-error'), style: const TextStyle(fontSize: 13, color: inkSoft)),
          const SizedBox(height: 10),
        ],
        Row(children: [
          MButton(error == null ? 'Download (${m.offerGb} GB)' : 'Try again', key: const Key('model-download'), filled: true, onPressed: () => unawaited(_download())),
          const SizedBox(width: 10),
          MButton('Not now', key: const Key('model-skip'), ghost: true, onPressed: () => _go(FirstRunStep.headband)),
        ]),
      ],
    ]);
  }

  Widget _headband() {
    final Widget status;
    if (!widget.connected) {
      status = const StatusPill('Starting the engine…', key: Key('link-state'), dot: inkFaint);
    } else if (_found) {
      status = const StatusPill('Headband connected', key: Key('link-state'), dot: scopeGreen, glow: true);
    } else {
      status = Row(key: const Key('link-state'), mainAxisSize: MainAxisSize.min, children: [
        const SlowPulse(colour: fairAmber),
        const SizedBox(width: 10),
        const Text('Looking for the headband…', style: TextStyle(fontSize: 13.5, color: inkSoft)),
      ]);
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text(headbandText, key: Key('headband'), style: TextStyle(fontSize: 16, height: 1.6, color: inkBody)),
      const SizedBox(height: 18),
      Row(children: [Flexible(child: status)]),
      if (widget.connected && !_found && _notFound) ...[
        const SizedBox(height: 16),
        const Text('Not found yet. Three things to check:', key: Key('not-found'), style: TextStyle(fontSize: 13.5, color: ink)),
        const SizedBox(height: 8),
        for (final (i, tip) in headbandTips.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SizedBox(width: 20, child: Text('${i + 1}', style: const TextStyle(fontFamily: mono, fontSize: 12, color: caption))),
              Expanded(child: Text(tip, style: const TextStyle(fontSize: 13, height: 1.45, color: inkBody))),
            ]),
          ),
      ],
      const SizedBox(height: 14),
      const Text('Next, Fit shows each sensor and how to get a good reading.', style: smallCaption),
    ]);
  }
}

/// A dot that breathes slowly: something is being looked for.
class SlowPulse extends StatefulWidget {
  const SlowPulse({super.key, this.colour = inkFaint});
  final Color colour;

  @override
  State<SlowPulse> createState() => _SlowPulseState();
}

class _SlowPulseState extends State<SlowPulse> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1600))..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
        key: const Key('slow-pulse'),
        opacity: Tween(begin: .25, end: 1.0).animate(CurvedAnimation(parent: _c, curve: Curves.easeInOut)),
        child: Container(width: 9, height: 9, decoration: BoxDecoration(color: widget.colour, shape: BoxShape.circle)),
      );
}

/// The small drawings of first run (ux pass F1).
enum Drawing { head, lock, band }

class DrawingPainter extends CustomPainter {
  DrawingPainter(this.drawing);
  final Drawing drawing;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final line = stroke(paper(.45), 1.4);
    switch (drawing) {
      case Drawing.head: // the head from above: nose at the top, ears, the band and its sensors
        final head = Rect.fromCenter(center: c + const Offset(0, 4), width: 72, height: 86);
        canvas.drawOval(head, fill(paper(.03)));
        canvas.drawOval(head, line);
        canvas.drawPath(
          Path()
            ..moveTo(c.dx - 7, head.top + 1)
            ..quadraticBezierTo(c.dx, head.top - 9, c.dx + 7, head.top + 1),
          line,
        );
        for (final side in const [-1.0, 1.0]) {
          final e = Offset(c.dx + side * 36, c.dy + 4);
          canvas.drawPath(
            Path()
              ..moveTo(e.dx, e.dy - 10)
              ..quadraticBezierTo(e.dx + side * 9, e.dy, e.dx, e.dy + 10),
            line,
          );
        }
        canvas.drawArc(head.deflate(5), math.pi * 1.08, math.pi * .84, false, stroke(paper(.22), 5, round: false));
        for (final th in const [-112.0, -42.0, 42.0, 112.0]) {
          final t = th * math.pi / 180;
          final p = Offset(c.dx + 31 * math.sin(t), c.dy + 4 - 38 * math.cos(t));
          canvas.drawCircle(p, 4, fill(th.abs() < 90 ? accent : paper(.5)));
        }
      case Drawing.lock: // a lock: the shackle, the body, the keyhole
        final body = RRect.fromRectAndRadius(Rect.fromCenter(center: c + const Offset(0, 14), width: 64, height: 50), const Radius.circular(9));
        canvas.drawPath(
          Path()
            ..moveTo(c.dx - 20, c.dy - 11)
            ..lineTo(c.dx - 20, c.dy - 22)
            ..arcToPoint(Offset(c.dx + 20, c.dy - 22), radius: const Radius.circular(20))
            ..lineTo(c.dx + 20, c.dy - 11),
          stroke(paper(.45), 5),
        );
        canvas.drawRRect(body, fill(paper(.05)));
        canvas.drawRRect(body, line);
        canvas.drawCircle(c + const Offset(0, 9), 5, fill(accent));
        canvas.drawLine(c + const Offset(0, 12), c + const Offset(0, 23), stroke(accent, 3));
      case Drawing.band: // a head from the front with the band across the forehead
        final face = Rect.fromCenter(center: c + const Offset(0, 6), width: 66, height: 84);
        canvas.drawOval(face, fill(paper(.03)));
        canvas.drawOval(face, line);
        for (final side in const [-1.0, 1.0]) {
          canvas.drawOval(Rect.fromCenter(center: Offset(c.dx + side * 36, c.dy + 10), width: 10, height: 20), line);
        }
        final band = Path()
          ..moveTo(face.left - 3, c.dy - 2)
          ..quadraticBezierTo(c.dx, c.dy - 22, face.right + 3, c.dy - 2);
        canvas.drawPath(band, stroke(accent.withValues(alpha: .85), 7));
        for (final dx in const [-16.0, 16.0]) {
          canvas.drawCircle(Offset(c.dx + dx, c.dy - 10), 3, fill(canvasDeep));
        }
    }
  }

  @override
  bool shouldRepaint(DrawingPainter old) => old.drawing != drawing;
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

const _render = {Drawing.head: 'assets/renders/band-three.webp', Drawing.band: 'assets/renders/band-front.webp'};
