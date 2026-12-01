// The monitor window (015 stages 2b, 3b, 6): tabs Live (Overview | Signals | All data), Fit (Fit | Check
// the signal, 026), Look back and Learn; Settings from the gear; first run until it has been finished once. Look back opens on
// the whole day (019); a note can be written from any tab with the `n` key or Live's "Write a
// note". Plain widgets: state in, callbacks out; the controller (monitor_controller.dart) holds the
// connection and the lease.

import 'dart:async';
import 'dart:io';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'live_clock.dart';
import 'package:flutter/services.dart';

import 'first_run.dart';
import 'journal.dart';
import 'monitor_all_data.dart';
import 'monitor_controller.dart';
import 'monitor_day.dart';
import 'monitor_fit.dart';
import 'monitor_learn.dart';
import 'monitor_live.dart';
import 'monitor_lookback.dart';
import 'monitor_parts.dart';
import 'monitor_settings.dart';
import 'monitor_state.dart';
import 'monitor_try.dart';
import 'theme.dart';

export 'monitor_settings.dart' show MonitorActions;

enum LiveView { overview, signals, allData }

const liveViewNames = {LiveView.overview: 'Overview', LiveView.signals: 'Signals', LiveView.allData: 'All data'};

/// Fit's two views (026): where the sensors sit, and three short checks that the signal is real.
enum FitView { fit, check }

const fitViewNames = {FitView.fit: 'Fit', FitView.check: 'Check the signal'};

/// What Look back shows: the whole day, or one sitting.
enum LookbackView { day, session }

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
    this.fit = FitView.fit,
    this.actions = const MonitorActions(),
    this.firstRun = false,
    this.lookback = LookbackView.day,
    this.today,
  });

  final MonitorActions actions;
  final FitView fit; // the view Fit opens on
  final bool firstRun; // show first run instead of the tabs (015 decision 33)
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
  final LookbackView lookback; // what Look back opens on
  final String? today; // today's date for the Day view; this machine's when null

  @override
  State<MonitorView> createState() => _MonitorViewState();
}

class _MonitorViewState extends State<MonitorView> {
  late MonitorTab _tab = widget.tab;
  late LiveView _live = widget.live;
  late FitView _fitView = widget.fit;
  late LookbackView _lookback = widget.lookback;
  double? _fitSince; // the engine clock when Fit was opened
  bool _settings = false;
  bool _writing = false; // the note box is open
  String _note = 'alpha'; // the note Learn opens on
  Experiment _experiment = Experiment.eyes; // the check Fit › Check the signal opens on
  int _checkOpened = 0; // a new checks page each time a link opens one
  final _tried = <Experiment, DateTime>{}; // when each experiment was last done

  @override
  void initState() {
    super.initState();
    if (_tab == MonitorTab.fit) _fitSince = widget.state.now;
    if (_tab == MonitorTab.lookBack) widget.onOpenLookback?.call();
    HardwareKeyboard.instance.addHandler(_key);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_key);
    super.dispose();
  }

  /// `n` opens the note box from anywhere in the window, unless words are being typed somewhere.
  bool _key(KeyEvent e) {
    if (e is KeyDownEvent && e.logicalKey == LogicalKeyboardKey.escape && _writing && mounted) {
      setState(() => _writing = false); // Esc closes the note box wherever the focus went
      return true;
    }
    if (e is! KeyDownEvent || e.logicalKey != LogicalKeyboardKey.keyN) return false;
    final keys = HardwareKeyboard.instance;
    if (keys.isControlPressed || keys.isAltPressed || keys.isMetaPressed) return false;
    if (!mounted || _writing || _settings || widget.firstRun || widget.state.forgetting) return false;
    final typing = FocusManager.instance.primaryFocus?.context?.findAncestorStateOfType<EditableTextState>() != null;
    if (typing) return false;
    _write();
    return true;
  }

  void _write() => setState(() => _writing = true);

  @override
  void didUpdateWidget(MonitorView old) {
    super.didUpdateWidget(old);
    if (old.firstRun && !widget.firstRun) {
      // First run ends on Fit (decision 33).
      _tab = MonitorTab.fit;
      _fitSince = widget.state.now;
    }
  }

  void _open(MonitorTab tab) {
    if (laterTabs.contains(tab) || tab == _tab) return;
    setState(() {
      _tab = tab;
      if (tab == MonitorTab.fit) _fitSince = widget.state.now;
      if (tab == MonitorTab.lookBack) _lookback = LookbackView.day; // Look back opens on the day
    });
    if (tab == MonitorTab.lookBack) widget.onOpenLookback?.call();
  }

  /// Seconds on Fit so far, by the engine's clock: "Start anyway" waits 2 minutes.
  double get _onFit => _fitSince == null ? 0 : widget.state.now - _fitSince!;

  /// Learn, opened on `id` (Live's "Read more in Learn ›").
  void _learn(String id) => setState(() {
        _note = id;
        _tab = MonitorTab.learn;
      });

  /// Live › Signals (Learn's "See it live ›").
  void _seeLive() => setState(() {
        _tab = MonitorTab.live;
        _live = LiveView.signals;
      });

  /// Fit › Check the signal, opened on `e` (Learn's "Check it ›").
  void _check(Experiment e) => setState(() {
        _experiment = e;
        _checkOpened++;
        _fitView = FitView.check;
        _open(MonitorTab.fit);
      });

  /// The experiments done today, on this machine's calendar.
  Set<Experiment> get _doneToday {
    final now = DateTime.now();
    return {
      for (final e in _tried.entries)
        if (e.value.year == now.year && e.value.month == now.month && e.value.day == now.day) e.key,
    };
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.state;
    return Material(
      color: canvas,
      child: DecoratedBox(
        decoration: const BoxDecoration(
          // the glow's brightest point sits above the window, so no smudge shows mid-screen (ux 030)
          gradient: RadialGradient(
            center: Alignment(-0.3, -1.3),
            radius: 1.6,
            colors: [windowGlow, canvasDeep, canvasEdge],
            stops: [0, .48, 1],
          ),
        ),
        child: Stack(children: [
          Positioned.fill(child: _window(s)),
          if (_settings && !widget.firstRun) ...[
            Positioned.fill(
              child: GestureDetector(
                onTap: () => setState(() => _settings = false),
                child: const ColoredBox(color: scrim),
              ),
            ),
            Positioned(
              top: 12,
              right: 16,
              bottom: 16,
              width: 460,
              child: SettingsSheet(
                state: s,
                actions: widget.actions,
                connected: widget.engineRunning,
                onClose: () => setState(() => _settings = false),
              ),
            ),
          ],
          if (_writing && !widget.firstRun && !s.forgetting) ...[
            Positioned.fill(
              child: GestureDetector(
                onTap: () => setState(() => _writing = false),
                child: const ColoredBox(color: scrim),
              ),
            ),
            Positioned(
              top: 112,
              left: 32,
              right: 32,
              child: Center(
                child: SizedBox(
                  width: 580,
                  child: WriteSheet(
                    tags: noteTags(s.answers),
                    onSave: widget.actions.writeNote ?? (_, _) async => ('not connected', null),
                    onClose: () => setState(() => _writing = false),
                  ),
                ),
              ),
            ),
          ],
        ]),
      ),
    );
  }

  Widget _window(MonitorState s) {
    final Widget page;
    if (s.forgetting) {
      page = const Center(child: Text(deletingText, key: Key('deleting'), style: TextStyle(fontSize: 16, color: inkSoft)));
    } else if (widget.firstRun) {
      page = FirstRunPage(state: s, actions: widget.actions, connected: widget.engineRunning);
    } else {
      page = _page(s);
    }
    final tabs = !widget.firstRun && !s.forgetting;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          TopBar(
            tab: _tab,
            onTab: _open,
            trailing: tabs ? _status(s) : const [],
            tabs: tabs,
            onSettings: tabs ? () => setState(() => _settings = true) : null,
          ),
          Expanded(
            child: Stack(children: [
              Positioned.fill(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(32, 16, 32, 24),
                  child: AtLeast(minHeight: 600, child: LiveClockHost(state: s, child: page)),
                ),
              ),
              if (tabs && _tab == MonitorTab.live)
                Positioned(
                  top: 2,
                  left: 0,
                  right: 0,
                  child: Center(
                    child: Segments<LiveView>(
                      values: LiveView.values,
                      label: (v) => liveViewNames[v]!,
                      selected: _live,
                      onSelect: (v) => setState(() => _live = v),
                      small: true,
                    ),
                  ),
                ),
              if (tabs && _tab == MonitorTab.fit)
                Positioned(
                  top: 2,
                  left: 0,
                  right: 0,
                  child: Center(
                    child: Segments<FitView>(
                      values: FitView.values,
                      label: (v) => fitViewNames[v]!,
                      selected: _fitView,
                      onSelect: (v) => setState(() => _fitView = v),
                      small: true,
                    ),
                  ),
                ),
            ]),
          ),
        ]);
  }

  Widget _page(MonitorState s) => switch (_tab) {
        MonitorTab.lookBack when _lookback == LookbackView.day => DayPage(
            day: s.day,
            connected: widget.engineRunning,
            today: widget.today,
            onDay: (date) => widget.actions.day?.call(date),
            onSession: (id) {
              setState(() => _lookback = LookbackView.session);
              widget.actions.session?.call(id);
            },
          ),
        MonitorTab.lookBack => LookbackPage(
            lookback: s.shown,
            connected: widget.engineRunning,
            patterns: s.patterns,
            onPrevious: widget.hasPrevious ? widget.onPrevious : null,
            onNext: widget.hasNext ? widget.onNext : null,
            onDay: () => setState(() => _lookback = LookbackView.day),
          ),
        MonitorTab.fit when _fitView == FitView.check => Padding(
            padding: const EdgeInsets.only(top: 30), // under the Fit | Check the signal switch
            child: ChecksPage(
              key: ValueKey('check-$_checkOpened'),
              state: s,
              connected: widget.engineRunning,
              onChime: widget.actions.chime,
              initial: _experiment,
              done: _doneToday,
              onDone: (e) => setState(() => _tried[e] = DateTime.now()),
            ),
          ),
        MonitorTab.fit => FitPage(state: s, onStart: () => _open(MonitorTab.live), onFit: _onFit),
        MonitorTab.learn => LearnPage(
            key: ValueKey('learn-$_note'),
            notes: s.notes,
            connected: widget.engineRunning,
            initial: _note,
            onSeeLive: _seeLive,
            onCheck: _check,
          ),
        _ => switch (_live) {
            LiveView.overview => LiveOverview(state: s, onMark: widget.onMark, onWrite: _write),
            LiveView.signals => LiveSignals(state: s, onMark: widget.onMark, onLearn: _learn, onWrite: _write),
            LiveView.allData => LiveAllData(state: s, onMark: widget.onMark, onWrite: _write),
          },
      };

  /// The same pills on every tab (ux pass G1): the signal, recording, quiet; the gear follows.
  List<Widget> _status(MonitorState s) {
    final (text, colour) = signalPill(s, widget.engineRunning);
    final narrow = MediaQuery.sizeOf(context).width < 1100; // the tabs keep their room
    return [
      StatusPill(text, dot: colour, glow: colour != inkFaint),
      if (widget.engineRunning && s.recording) StatusPill('Recording · private', dot: inkSoft, compact: narrow),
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

/// Opens `path` in the system's file manager, on its own; nothing happens without one.
Future<void> openInFiles(String path) async {
  final exe = Platform.isWindows ? 'explorer' : (Platform.isMacOS ? 'open' : 'xdg-open');
  try {
    await Process.start(exe, [path], mode: ProcessStartMode.detached);
  } on ProcessException {
    // no file manager to open it with; the path is shown and can be copied
  }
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
          firstRun: c.firstRun,
          actions: MonitorActions(
            chime: c.chime,
            setTone: c.setTone,
            watchModel: c.watchModel,
            fetchModel: c.fetchModel,
            useModel: c.useModel,
            export: c.export,
            forget: c.forget,
            finishFirstRun: c.finishFirstRun,
            showFirstRun: c.showFirstRun,
            openFolder: (path) => unawaited(openInFiles(path)),
            writeNote: c.writeNote,
            day: c.openDay,
            session: c.show,
          ),
        ),
      ),
    );
  }
}
