// The strip (005d, "quiet horizon"): the bar, and below it a check-in, a note being written (019)
// or the chat. Plain widgets: state in, callbacks out. The parts live in strip_bar.dart,
// checkin_panel.dart, journal.dart and chat_sheet.dart.

import 'package:material_ui/material_ui.dart';

import 'chat_sheet.dart';
import 'checkin_panel.dart';
import 'journal.dart';
import 'monitor_state.dart' show noteTags;
import 'mini_strip.dart';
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
    this.writing = false,
    this.onWrite,
    this.onSaveNote,
    this.mini = false,
    this.onMini,
    this.miniView = MiniView.time,
    this.onMiniView,
    this.onStop,
    this.onStart,
    this.onCardAction,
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
  final bool writing; // the note box is open below the bar
  final VoidCallback? onWrite; // opens or closes it; no "write" pill when null
  final SaveNote? onSaveNote;
  final bool mini; // made small (033): only the pill shows
  final VoidCallback? onMini; // makes it small, or opens it again; no button when null
  final MiniView miniView; // what the pill shows (040)
  final void Function(MiniView view)? onMiniView;
  final VoidCallback? onStop; // 045: the strip's stop button
  final VoidCallback? onStart; // 045: Start where a bundled engine can be started
  final void Function(Map<String, dynamic> action)? onCardAction; // a card's button (034)

  @override
  Widget build(BuildContext context) {
    final checkin = state.checkin;
    if (mini) {
      return Material(
        color: canvas,
        child: MiniStrip(state: state, engineRunning: engineRunning, onExpand: onMini ?? () {}, view: miniView, onView: onMiniView),
      );
    }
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
            onWrite: onWrite,
            writing: writing,
            onMini: onMini,
            onStop: onStop,
            onStart: onStart,
          ),
          // The horizon along the bar's bottom edge is the rule between the bar and a panel.
          if (engineRunning && checkin != null)
            CheckinPanel(checkin: checkin, onAnswer: onAnswer, tone: state.tone, onTone: onTone, onNotNow: onNotNow),
          // a note keeps its words while a check-in comes and goes above it
          if (engineRunning && writing)
            Padding(
              key: const Key('write-panel'),
              padding: const EdgeInsets.fromLTRB(22, 16, 22, 18),
              child: NoteComposer(
                tags: noteTags(state.answers),
                onSave: onSaveNote ?? (_, _) async => ('not connected', null),
                onClose: onWrite ?? () {},
              ),
            ),
          if (engineRunning && chatOpen && checkin == null && !writing) ...[
            Flexible(
              // takes what the window has left, up to its own height; the lines shrink, not the ask field
              child: ChatSheet(state: state, onAsk: onAsk ?? (_) {}, onCloud: onCloud ?? (_) {}, onCardAction: onCardAction),
            ),
          ],
        ],
      ),
    );
  }
}
