// The chat the strip opens into (005d decision 9): the now-card on top, the engine's words exactly
// as sent, the wearer's own lines, and the switch to the cloud model. Every cloud line has a badge.

import 'a2ui.dart';

import 'package:material_ui/material_ui.dart';

import 'checkin_panel.dart' show SendButton;
import 'now_card.dart';
import 'strip_state.dart';
import 'theme.dart';

const sheetHeight = 470.0;

/// What to ask, before anything has been asked (038: an empty box gave no way in).
const starters = ['What are you seeing right now?', 'What has changed since I started?', 'What do these numbers mean?'];
const _cardPinnedFrom = 380.0; // below this the card scrolls with the lines instead

class ChatSheet extends StatefulWidget {
  const ChatSheet({super.key, required this.state, required this.onAsk, required this.onCloud, this.onCardAction});

  final StripState state;
  final void Function(String text) onAsk;
  final void Function(bool on) onCloud;
  final void Function(Map<String, dynamic> action)? onCardAction; // a card's button (034)

  @override
  State<ChatSheet> createState() => _ChatSheetState();
}

class _ChatSheetState extends State<ChatSheet> {
  final _input = TextEditingController();

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  void _send() {
    final text = _input.text.trim();
    if (text.isEmpty) return;
    widget.onAsk(text);
    _input.clear();
  }

  /// The newest line is the wearer's: the engine owes an answer (a card follows an answer).
  bool get _waiting => widget.state.chat.isNotEmpty && widget.state.chat.last.role == 'you';

  /// Starters only in an empty chat: once anything is said, the newest line stays in sight.
  bool get _asked => widget.state.chat.isNotEmpty;

  @override
  Widget build(BuildContext context) {
    final card = Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
      child: NowCard(state: widget.state),
    );
    return Container(
      key: const Key('chat'),
      constraints: const BoxConstraints(maxHeight: sheetHeight),
      child: LayoutBuilder(
        builder: (context, box) {
          // a card under the newest answer shows the same numbers: the baseline card then scrolls with
          // the lines instead of taking the top (034)
          final chat = widget.state.chat;
          final carded = chat.isNotEmpty && chat.last.role == 'card';
          final pinned = box.maxHeight >= _cardPinnedFrom && !carded;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (pinned) card,
              Expanded(
                // lines fade out under the top edge instead of being cut (038)
                child: ShaderMask(
                  blendMode: BlendMode.dstIn,
                  shaderCallback: (r) => const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0x00000000), Color(0xFF000000)],
                    stops: [0, .06],
                  ).createShader(r),
                  child: ListView(
                    reverse: true, // the newest line at the bottom, in sight
                    padding: const EdgeInsets.fromLTRB(22, 14, 22, 4),
                    children: [
                      // in the list, just above the ask field: they scroll, so they never push it out of sight
                      if (!_asked)
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            children: [
                              for (final (i, q) in starters.indexed)
                                ActionChip(
                                  key: Key('starter-$i'),
                                  label: Text(q, style: const TextStyle(fontSize: 12.5, color: inkSoft)),
                                  backgroundColor: surface,
                                  side: const BorderSide(color: hairline),
                                  shape: const StadiumBorder(),
                                  onPressed: () => widget.onAsk(q),
                                ),
                            ],
                          ),
                        ),
                      if (_waiting) const _Thinking(),
                      for (final line in widget.state.chat.reversed)
                        if (line.role == 'card')
                          if (widget.state.cards[line.text] case final card?)
                            A2uiCard(key: ValueKey('card-${line.text}'), card: card, onAction: widget.onCardAction ?? (_) {})
                          else
                            const SizedBox.shrink()
                        else
                          _Line(line),
                      if (!pinned)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: NowCard(state: widget.state),
                        ),
                    ],
                  ),
                ),
              ),
              _AskField(controller: _input, cloud: widget.state.cloud, onSend: _send, onCloud: widget.onCloud),
            ],
          );
        },
      ),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line(this.line);
  final ChatLine line;

  @override
  Widget build(BuildContext context) {
    if (line.role == 'you') {
      return Align(
        alignment: Alignment.centerRight,
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 5),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          constraints: const BoxConstraints(maxWidth: 560),
          decoration: const BoxDecoration(
            color: surfaceRaised,
            borderRadius: BorderRadius.only(
              topLeft: Radius.circular(16),
              topRight: Radius.circular(16),
              bottomLeft: Radius.circular(16),
              bottomRight: Radius.circular(4),
            ),
          ),
          child: Text(line.text, style: const TextStyle(color: ink, fontSize: 14, height: 1.4)),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text('MUFUSE', style: label.copyWith(color: accentText)),
              if (line.tag != null) ...[const SizedBox(width: 8), _Tag(line.tag!)],
              if (line.cloud) ...[const SizedBox(width: 8), const _CloudBadge()],
            ],
          ),
          const SizedBox(height: 3),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: SelectableText(line.text, style: const TextStyle(color: inkReading, fontSize: 14.5, height: 1.45)),
          ),
        ],
      ),
    );
  }
}

/// While the engine works on an answer (a local model takes a few seconds).
class _Thinking extends StatelessWidget {
  const _Thinking();

  @override
  Widget build(BuildContext context) => Padding(
    key: const Key('thinking'),
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('MUFUSE', style: label.copyWith(color: accentText)),
        const SizedBox(height: 3),
        const Text(
          'looking at your signal…',
          style: TextStyle(color: caption, fontSize: 14, fontStyle: FontStyle.italic),
        ),
      ],
    ),
  );
}

class _Tag extends StatelessWidget {
  const _Tag(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
    decoration: const BoxDecoration(color: surfaceRaised, borderRadius: BorderRadius.all(Radius.circular(99))),
    child: Text(
      text,
      style: const TextStyle(fontFamily: mono, fontSize: 10.5, color: inkSoft),
    ),
  );
}

class _CloudBadge extends StatelessWidget {
  const _CloudBadge();

  @override
  Widget build(BuildContext context) => Container(
    key: const Key('cloud-badge'),
    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
    decoration: BoxDecoration(
      border: Border.all(color: accent),
      borderRadius: BorderRadius.circular(99),
    ),
    child: const Text(
      'cloud',
      style: TextStyle(fontFamily: mono, color: accent, fontSize: 10.5),
    ),
  );
}

class _AskField extends StatelessWidget {
  const _AskField({required this.controller, required this.cloud, required this.onSend, required this.onCloud});

  final TextEditingController controller;
  final bool cloud;
  final VoidCallback onSend;
  final void Function(bool on) onCloud;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.fromLTRB(16, 8, 16, 14),
    padding: const EdgeInsets.fromLTRB(18, 3, 5, 3),
    decoration: BoxDecoration(
      color: surface,
      borderRadius: BorderRadius.circular(99),
      border: Border.all(color: cloud ? accent : Colors.transparent),
    ),
    child: Row(
      children: [
        Expanded(
          child: TextField(
            key: const Key('ask'),
            controller: controller,
            autofocus: true, // opening the chat is asking to type (032)
            style: const TextStyle(color: ink, fontSize: 14),
            decoration: const InputDecoration.collapsed(
              hintText: 'Ask what it’s seeing…',
              hintStyle: TextStyle(color: caption),
            ),
            onSubmitted: (_) => onSend(),
          ),
        ),
        Text(
          cloud ? 'cloud model' : 'local · this PC',
          style: TextStyle(fontFamily: mono, fontSize: 11, color: cloud ? accent : caption),
        ),
        Transform.scale(
          scale: 0.7,
          child: Switch(key: const Key('cloud-switch'), value: cloud, onChanged: onCloud),
        ),
        SendButton(key: const Key('ask-send'), onPressed: onSend),
      ],
    ),
  );
}
