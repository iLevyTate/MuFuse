// The 64 px bar (005d decision 4): logo, signal pill, clock, the now-line and the buttons, with
// the horizon along its bottom edge.

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import 'horizon.dart';
import 'logo.dart';
import 'strip_state.dart';
import 'theme.dart';
import 'window_controls.dart';

const startCommand = 'uv run mufuse serve';
const barHeight = 64.0;

Color qualityColour(Quality q) => switch (q) {
      Quality.good => scopeGreen,
      Quality.fair => fairAmber,
      Quality.poor => clipRed,
      Quality.waiting => inkFaint,
    };

class StripBar extends StatelessWidget {
  const StripBar({
    super.key,
    required this.state,
    required this.engineRunning,
    required this.onCheckIn,
    required this.onChat,
    required this.onMark,
    required this.onSnooze,
    this.error,
    this.chatOpen = false,
    this.onMonitor,
    this.onWrite,
    this.writing = false,
    this.onMini,
    this.onStop,
    this.onStart,
  });

  final StripState state;
  final bool engineRunning;
  final VoidCallback onCheckIn;
  final VoidCallback onChat;
  final Future<String?> Function() onMark;
  final VoidCallback onSnooze;
  final String? error;
  final bool chatOpen;

  /// Opens the monitor window (015 decision 13); no pill when null.
  final VoidCallback? onMonitor;

  /// Opens or closes the note box below the bar (019); no pill when null.
  final VoidCallback? onWrite;
  final bool writing;
  final VoidCallback? onMini; // makes the strip small (033); no button when null
  final VoidCallback? onStop; // 045: ends the session and the engine; no button when null
  final VoidCallback? onStart; // 045: starts the bundled engine; the command to copy when null

  @override
  Widget build(BuildContext context) => SizedBox(
        height: barHeight,
        child: Stack(children: [
          // no system title bar (029): the bar moves the window, and closes it
          WindowDrag(
            maximize: false,
            child: Padding(
              padding: const EdgeInsets.only(left: 18, right: 8),
              child: Row(children: [
                const MuLogo(size: 28),
                const SizedBox(width: 14),
                ...engineRunning ? _live() : _missing(),
                const SizedBox(width: 6),
                const WindowButtons(maximize: false),
              ]),
            ),
          ),
          if (engineRunning)
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: 14,
              child: Horizon(started: state.started, now: state.now, moments: state.moments),
            ),
        ]),
      );

  List<Widget> _live() {
    final checkinOpen = state.checkin != null;
    return [
      _Dot(colour: qualityColour(state.quality)),
      const SizedBox(width: 8),
      // gives way first when the bar is full, cut with an ellipsis (ux 030)
      Flexible(
        child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 130),
        child: Text(
          state.qualityText,
          key: const Key('quality'),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 12.5, color: inkSoft),
        ),
        ),
      ),
      const SizedBox(width: 16),
      Text(
        state.clock,
        key: const Key('clock'),
        style: const TextStyle(fontFamily: mono, fontSize: 16, color: ink, fontFeatures: [FontFeature.tabularFigures()]),
      ),
      const SizedBox(width: 16),
      Expanded(child: _line()),
      if (lowBattery(state.battery) case final colour?) ...[
        _Chip('battery ${state.battery}%', key: const Key('battery'), colour: colour),
        const SizedBox(width: 8),
      ],
      if (state.snoozed) ...[_Chip(snoozeWord(state.snoozedUntil)), const SizedBox(width: 8)],
      _Pill(
        label: 'check in',
        icon: Icons.schedule_rounded,
        filled: !checkinOpen,
        active: checkinOpen,
        onPressed: checkinOpen ? null : onCheckIn,
      ),
      const SizedBox(width: 6),
      Tooltip(
        message: chatOpen ? 'close chat' : 'open the chat',
        child: _Pill(label: 'chat', icon: Icons.chat_bubble_outline_rounded, active: chatOpen, onPressed: onChat),
      ),
      const SizedBox(width: 6),
      _MarkButton(onMark: onMark),
      if (onWrite != null) ...[
        const SizedBox(width: 6),
        Tooltip(
          message: writing ? 'close the note' : 'write a note',
          child: _Pill(key: const Key('write'), label: 'write', icon: Icons.edit_note_rounded, active: writing, onPressed: onWrite),
        ),
      ],
      if (onMonitor != null) ...[
        const SizedBox(width: 6),
        Tooltip(
          message: 'open the monitor window',
          child: _Pill(label: 'monitor', icon: Icons.open_in_new_rounded, onPressed: onMonitor),
        ),
      ],
      const SizedBox(width: 6),
      Tooltip(
        message: state.snoozed ? 'check-ins ${snoozeWord(state.snoozedUntil)} · click to resume' : 'snooze check-ins for an hour',
        child: _Round(
          key: const Key('snooze'),
          icon: state.snoozed ? Icons.dark_mode_rounded : Icons.dark_mode_outlined,
          onPressed: onSnooze, // while snoozed it resumes (040)
        ),
      ),
      if (onStop != null) ...[
        const SizedBox(width: 6),
        Tooltip(
          message: 'stop recording: end the session and close the engine',
          child: _Round(key: const Key('stop'), icon: Icons.power_settings_new_rounded, onPressed: onStop),
        ),
      ],
      if (onMini != null) ...[
        const SizedBox(width: 6),
        Tooltip(
          message: 'make small: a pill you can drag anywhere',
          child: _Round(key: const Key('make-small'), icon: Icons.close_fullscreen_rounded, onPressed: onMini),
        ),
      ],
    ];
  }

  /// The engine's line as sent; when it lists measures, the ones that moved are in bold.
  Widget _line() {
    if (error != null) {
      return Text(error!, key: const Key('line'), overflow: TextOverflow.ellipsis, style: const TextStyle(color: fairAmber, fontSize: 14.5));
    }
    final parts = state.line.split(' · ');
    final listed = parts.length > 1;
    bool moved(String part) => listed && !part.endsWith(' usual') && !part.endsWith(' steady');
    const strong = TextStyle(color: ink, fontWeight: FontWeight.w600);
    return Text.rich(
      TextSpan(children: [
        for (final (i, part) in parts.indexed) ...[
          if (i > 0) const TextSpan(text: ' · '),
          TextSpan(text: part, style: moved(part) ? strong : null),
        ],
      ]),
      key: const Key('line'),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: const TextStyle(color: inkSoft, fontSize: 14.5),
    );
  }

  List<Widget> _missing() => [
        const _Pulse(),
        const SizedBox(width: 10),
        const Text('Engine not running', key: Key('missing'), style: TextStyle(color: ink, fontSize: 14.5, fontWeight: FontWeight.w500)),
        const SizedBox(width: 12),
        // 045: the installed app starts its own engine; in development, the command to run
        if (onStart != null)
          _Pill(key: const Key('start'), label: 'start', icon: Icons.play_arrow_rounded, filled: true, onPressed: onStart)
        else
          const _CopyCommand(),
        const SizedBox(width: 12),
        const Expanded(
          child: Text(
            'looking for it…',
            textAlign: TextAlign.right,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: caption, fontSize: 12.5),
          ),
        ),
        const SizedBox(width: 8),
      ];
}

class _Dot extends StatelessWidget {
  const _Dot({required this.colour});
  final Color colour;

  @override
  Widget build(BuildContext context) => Container(
        key: const Key('dot'),
        width: 8,
        height: 8,
        decoration: BoxDecoration(
          color: colour,
          shape: BoxShape.circle,
          boxShadow: [BoxShadow(color: colour.withValues(alpha: 0.55), blurRadius: 8)],
        ),
      );
}

class _Chip extends StatelessWidget {
  const _Chip(this.text, {super.key, this.colour});
  final String text;
  final Color? colour; // a warning in a status colour; plain otherwise

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: const BoxDecoration(color: surfaceRaised, borderRadius: BorderRadius.all(Radius.circular(99))),
        child: Text(text, style: TextStyle(fontFamily: mono, fontSize: 11, color: colour ?? inkSoft)),
      );
}

/// A rounded button: filled amber for the one main action, a soft surface otherwise.
class _Pill extends StatelessWidget {
  const _Pill({super.key, required this.label, required this.icon, required this.onPressed, this.filled = false, this.active = false});

  final String label;
  final IconData icon;
  final VoidCallback? onPressed;
  final bool filled;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final fg = filled ? onAccent : (active ? ink : inkSoft);
    return TextButton.icon(
      onPressed: onPressed,
      icon: Icon(icon, size: 15),
      label: Text(label),
      style: TextButton.styleFrom(
        foregroundColor: fg,
        disabledForegroundColor: active ? ink : inkFaint,
        backgroundColor: filled ? accent : (active ? surfaceRaised : surface),
        disabledBackgroundColor: active ? surfaceRaised : surface,
        textStyle: const TextStyle(fontFamily: sans, fontSize: 13, fontWeight: FontWeight.w500),
        padding: const EdgeInsets.symmetric(horizontal: 13),
        minimumSize: const Size(0, 34),
        shape: const StadiumBorder(),
      ),
    );
  }
}

class _Round extends StatelessWidget {
  const _Round({super.key, required this.icon, required this.onPressed});
  final IconData icon;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => IconButton(
        onPressed: onPressed,
        icon: Icon(icon, size: 17),
        style: IconButton.styleFrom(
          foregroundColor: inkSoft,
          disabledForegroundColor: accent,
          backgroundColor: surface,
          disabledBackgroundColor: surface,
          fixedSize: const Size(34, 34),
          minimumSize: const Size(34, 34),
        ),
      );
}

/// Mark, and say "marked ✓" for a moment once the engine took it (005d decision 4).
class _MarkButton extends StatefulWidget {
  const _MarkButton({required this.onMark});
  final Future<String?> Function() onMark;

  @override
  State<_MarkButton> createState() => _MarkButtonState();
}

class _MarkButtonState extends State<_MarkButton> {
  bool _marked = false;
  Timer? _back;

  Future<void> _press() async {
    final error = await widget.onMark();
    if (!mounted || error != null) return;
    setState(() => _marked = true);
    _back?.cancel();
    _back = Timer(const Duration(milliseconds: 1500), () {
      if (mounted) setState(() => _marked = false);
    });
  }

  @override
  void dispose() {
    _back?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _Pill(
        label: _marked ? 'marked ✓' : 'mark',
        icon: _marked ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
        active: _marked,
        onPressed: _press,
      );
}

/// The command to start the engine; a tap copies it.
class _CopyCommand extends StatefulWidget {
  const _CopyCommand();

  @override
  State<_CopyCommand> createState() => _CopyCommandState();
}

class _CopyCommandState extends State<_CopyCommand> {
  bool _copied = false;
  Timer? _back;

  Future<void> _copy() async {
    await Clipboard.setData(const ClipboardData(text: startCommand));
    if (!mounted) return;
    setState(() => _copied = true);
    _back?.cancel();
    _back = Timer(const Duration(milliseconds: 1500), () {
      if (mounted) setState(() => _copied = false);
    });
  }

  @override
  void dispose() {
    _back?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Tooltip(
        message: 'copy',
        child: InkWell(
          onTap: _copy,
          borderRadius: BorderRadius.circular(8),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(color: surface, borderRadius: BorderRadius.circular(8), border: Border.all(color: hairline)),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              const Text(startCommand, style: TextStyle(fontFamily: mono, fontSize: 12.5, color: ink)),
              const SizedBox(width: 8),
              Text(_copied ? 'copied' : '⧉', style: const TextStyle(fontFamily: mono, fontSize: 11, color: inkSoft)),
            ]),
          ),
        ),
      );
}

/// A slow breathing dot while the strip looks for the engine.
class _Pulse extends StatefulWidget {
  const _Pulse();

  @override
  State<_Pulse> createState() => _PulseState();
}

class _PulseState extends State<_Pulse> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1600))..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
        opacity: Tween(begin: 0.25, end: 1.0).animate(CurvedAnimation(parent: _c, curve: Curves.easeInOut)),
        child: const _Dot(colour: inkFaint),
      );
}

/// "snoozed till 15:40", in local time; "snoozed" when the engine did not say until when (040).
String snoozeWord(double? until) {
  if (until == null) return 'snoozed';
  final at = DateTime.fromMillisecondsSinceEpoch((until * 1000).round());
  return 'snoozed till ${at.hour.toString().padLeft(2, '0')}:${at.minute.toString().padLeft(2, '0')}';
}

/// The colour a battery warning takes (042): amber at 20% or less, red at 10% or less; null when
/// there is nothing to say. It grades the headband, never the person.
Color? lowBattery(int? pct) => pct == null || pct > 20 ? null : (pct <= 10 ? clipRed : fairAmber);
