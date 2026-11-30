// The monitor window (015 stage 2b): tabs Live (Overview | Signals), Fit and Look back; Try it and
// Learn come in stage 3 and are shown greyed. Plain widgets: state in, callbacks out; the
// controller (monitor_controller.dart) holds the connection and the lease.

import 'dart:ui';

import 'package:flutter/material.dart';

import 'monitor_controller.dart';
import 'monitor_fit.dart';
import 'monitor_live.dart';
import 'monitor_lookback.dart';
import 'monitor_parts.dart';
import 'monitor_state.dart';
import 'theme.dart';

enum LiveView { overview, signals }

class MonitorView extends StatefulWidget {
  const MonitorView({
    super.key,
    required this.state,
    required this.engineRunning,
    required this.onMark,
    this.onOpenLookback,
    this.onPrevious,
    this.onNext,
    this.hasPrevious = false,
    this.hasNext = false,
    this.tab = MonitorTab.live,
    this.live = LiveView.overview,
  });

  final MonitorState state;
  final bool engineRunning;
  final Future<String?> Function(String label) onMark;
  final VoidCallback? onOpenLookback;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;
  final bool hasPrevious;
  final bool hasNext;
  final MonitorTab tab; // the tab it opens on
  final LiveView live;

  @override
  State<MonitorView> createState() => _MonitorViewState();
}

class _MonitorViewState extends State<MonitorView> {
  late MonitorTab _tab = widget.tab;
  late LiveView _live = widget.live;
  double? _fitSince; // the engine clock when Fit was opened

  @override
  void initState() {
    super.initState();
    if (_tab == MonitorTab.fit) _fitSince = widget.state.now;
    if (_tab == MonitorTab.lookBack) widget.onOpenLookback?.call();
  }

  void _open(MonitorTab tab) {
    if (laterTabs.contains(tab) || tab == _tab) return;
    setState(() {
      _tab = tab;
      if (tab == MonitorTab.fit) _fitSince = widget.state.now;
    });
    if (tab == MonitorTab.lookBack) widget.onOpenLookback?.call();
  }

  /// "Continue anyway" shows after 2 minutes on Fit, by the engine's clock.
  bool get _showContinue => _fitSince != null && widget.state.now - _fitSince! >= 120;

  @override
  Widget build(BuildContext context) {
    final s = widget.state;
    return Material(
      color: canvas,
      child: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: RadialGradient(
            center: Alignment(-0.2, -0.2),
            radius: 1.1,
            colors: [Color(0xFF262017), Color(0xFF1B1814), Color(0xFF141210)],
            stops: [0, .48, 1],
          ),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          TopBar(tab: _tab, onTab: _open, trailing: _status(s)),
          Expanded(
            child: Stack(children: [
              Positioned.fill(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(32, 16, 32, 24),
                  child: AtLeast(minHeight: 600, child: _page(s)),
                ),
              ),
              if (_tab == MonitorTab.live)
                Positioned(
                  top: 2,
                  left: 0,
                  right: 0,
                  child: Center(
                    child: Segments<LiveView>(
                      values: LiveView.values,
                      label: (v) => v == LiveView.overview ? 'Overview' : 'Signals',
                      selected: _live,
                      onSelect: (v) => setState(() => _live = v),
                      small: true,
                    ),
                  ),
                ),
            ]),
          ),
        ]),
      ),
    );
  }

  Widget _page(MonitorState s) => switch (_tab) {
        MonitorTab.fit => FitPage(state: s, onStart: () => _open(MonitorTab.live), showContinue: _showContinue),
        MonitorTab.lookBack => LookbackPage(lookback: s.shown, connected: widget.engineRunning),
        _ => _live == LiveView.overview
            ? LiveOverview(state: s, onMark: widget.onMark)
            : LiveSignals(state: s, onMark: widget.onMark),
      };

  List<Widget> _status(MonitorState s) {
    if (_tab == MonitorTab.lookBack) {
      return [
        MButton('‹ previous', ghost: true, onPressed: widget.hasPrevious ? widget.onPrevious : null),
        MButton('next ›', ghost: true, onPressed: widget.hasNext ? widget.onNext : null),
      ];
    }
    if (_tab == MonitorTab.fit) {
      final on = widget.engineRunning && s.link == 'streaming';
      return [StatusPill(widget.engineRunning ? (on ? 'Headband connected' : 'Headband not connected') : 'Engine not running')];
    }
    final (text, colour) = signalPill(s, widget.engineRunning);
    return [
      StatusPill(text, dot: colour, glow: colour != inkFaint),
      if (widget.engineRunning && s.recording) const StatusPill('Recording · private', dot: inkSoft),
      if (widget.engineRunning && s.quiet) const StatusPill('Quiet'),
    ];
  }
}

/// The signal pill on Live: the forehead's reading, graded by colour (the signal, never the person).
(String, Color) signalPill(MonitorState s, bool engineRunning) {
  if (!engineRunning) return ('Engine not running', inkFaint);
  if (s.link.isNotEmpty && s.link != 'streaming') return ('Headband ${s.link}', clipRed);
  final contacts = [for (final f in forehead) s.contact(f)];
  if (contacts.every((c) => c == null)) return ('Waiting for a reading', inkFaint);
  final good = contacts.where((c) => c == 'good').length;
  if (good == 2) return ('Forehead reading', scopeGreen);
  if (good == 1) return ('One forehead sensor reading', fairAmber);
  return ('No forehead reading', clipRed);
}

/// The monitor window's app: started by the strip with `--monitor` (015 decision 13).
class MonitorApp extends StatefulWidget {
  const MonitorApp({super.key, required this.controller});
  final MonitorController controller;

  @override
  State<MonitorApp> createState() => _MonitorAppState();
}

class _MonitorAppState extends State<MonitorApp> {
  late final AppLifecycleListener _exit;

  @override
  void initState() {
    super.initState();
    // Give the lease back as the window closes; otherwise it runs out by itself within 30 s.
    _exit = AppLifecycleListener(
      onExitRequested: () async {
        await widget.controller.close();
        return AppExitResponse.exit;
      },
    );
  }

  @override
  void dispose() {
    _exit.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    return MaterialApp(
      title: 'MuFuse monitor',
      debugShowCheckedModeBanner: false,
      theme: stripTheme(),
      color: canvas,
      home: ListenableBuilder(
        listenable: c,
        builder: (context, _) => MonitorView(
          state: c.state,
          engineRunning: c.engineRunning,
          onMark: c.mark,
          onOpenLookback: () => c.openLookback(),
          onPrevious: () => c.previousSession(),
          onNext: () => c.nextSession(),
          hasPrevious: c.hasPrevious,
          hasNext: c.hasNext,
        ),
      ),
    );
  }
}
