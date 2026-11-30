// The strip (005d, "quiet horizon"): the bar, and below it a check-in or the chat. Plain widgets:
// state in, callbacks out. The parts live in strip_bar.dart, checkin_panel.dart and chat_sheet.dart.

import 'package:flutter/material.dart';

import 'chat_sheet.dart';
import 'checkin_panel.dart';
import 'strip_bar.dart';
import 'strip_state.dart';
import 'theme.dart';

export 'checkin_panel.dart' show CheckinPanel, ownWords;
export 'strip_bar.dart' show qualityColour, startCommand;
export 'theme.dart';

class StripView extends StatelessWidget {
  const StripView({
    super.key,
    required this.state,
    required this.engineRunning,
    required this.onCheckIn,
    required this.onMark,
    required this.onSnooze,
    required this.onAnswer,
    this.error,
    this.chatOpen = false,
    this.onChat,
    this.onAsk,
    this.onCloud,
    this.onTone,
    this.onMonitor,
    this.onNotNow,
  });

  final StripState state;
  final bool engineRunning;
  final VoidCallback onCheckIn;
  final Future<String?> Function() onMark;
  final VoidCallback onSnooze;
  final void Function(int id, String answer, String? text) onAnswer;
  final String? error;
  final bool chatOpen;
  final VoidCallback? onChat;
  final void Function(String text)? onAsk;
  final void Function(bool on)? onCloud;
  final void Function(bool on)? onTone;
  final VoidCallback? onMonitor;
  final VoidCallback? onNotNow; // "Not now" on a change prompt

  @override
  Widget build(BuildContext context) {
    final checkin = state.checkin;
    return Material(
      color: canvas,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          StripBar(
            state: state,
            engineRunning: engineRunning,
            error: error,
            chatOpen: chatOpen,
            onCheckIn: onCheckIn,
            onChat: onChat ?? () {},
            onMark: onMark,
            onSnooze: onSnooze,
            onMonitor: onMonitor,
          ),
          // The horizon along the bar's bottom edge is the rule between the bar and a panel.
          if (engineRunning && checkin != null)
            CheckinPanel(checkin: checkin, onAnswer: onAnswer, tone: state.tone, onTone: onTone, onNotNow: onNotNow),
          if (engineRunning && chatOpen && checkin == null) ...[
            Flexible(
              // takes what the window has left, up to its own height; the lines shrink, not the ask field
              child: ChatSheet(state: state, onAsk: onAsk ?? (_) {}, onCloud: onCloud ?? (_) {}),
            ),
          ],
        ],
      ),
    );
  }
}
