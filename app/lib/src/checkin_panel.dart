// The check-in: one neutral question, one-tap answers in the engine's order, or the wearer's own words.

import 'package:flutter/material.dart';

import 'strip_state.dart';
import 'theme.dart';

const ownWords = 'own words';

class CheckinPanel extends StatefulWidget {
  const CheckinPanel({super.key, required this.checkin, required this.onAnswer});

  final CheckinView checkin;
  final void Function(int id, String answer, String? text) onAnswer;

  @override
  State<CheckinPanel> createState() => _CheckinPanelState();
}

class _CheckinPanelState extends State<CheckinPanel> {
  bool _writing = false;
  final _words = TextEditingController();

  @override
  void dispose() {
    _words.dispose();
    super.dispose();
  }

  void _send() {
    final text = _words.text.trim();
    if (text.isEmpty) return;
    widget.onAnswer(widget.checkin.id, ownWords, text);
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.checkin;
    return Padding(
      key: const Key('checkin'),
      padding: const EdgeInsets.fromLTRB(22, 18, 22, 20),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        Text(c.question, style: const TextStyle(color: ink, fontSize: 20, letterSpacing: -0.2)),
        const SizedBox(height: 14),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final a in c.answers)
            OutlinedButton(
              key: Key('answer:$a'),
              onPressed: () => a == ownWords ? setState(() => _writing = true) : widget.onAnswer(c.id, a, null),
              style: OutlinedButton.styleFrom(
                foregroundColor: a == ownWords && _writing ? phosphorAmber : const Color(0xFFDCD6CA),
                backgroundColor: a == ownWords && _writing ? const Color(0x29F59E0B) : surface,
                side: BorderSide.none,
                shape: const StadiumBorder(),
                textStyle: const TextStyle(fontFamily: sans, fontSize: 13.5),
                padding: const EdgeInsets.symmetric(horizontal: 16),
                minimumSize: const Size(0, 36),
              ),
              child: Text(a),
            ),
        ]),
        if (_writing) ...[
          const SizedBox(height: 12),
          _Field(
            fieldKey: const Key('words'),
            sendKey: const Key('send'),
            controller: _words,
            hint: 'in your own words',
            onSend: _send,
          ),
        ],
      ]),
    );
  }
}

/// A rounded text field with a round send button, shared by the check-in and the chat.
class _Field extends StatelessWidget {
  const _Field({required this.fieldKey, required this.sendKey, required this.controller, required this.hint, required this.onSend});

  final Key fieldKey;
  final Key sendKey;
  final TextEditingController controller;
  final String hint;
  final VoidCallback onSend;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(18, 4, 5, 4),
        decoration: const BoxDecoration(color: surface, borderRadius: BorderRadius.all(Radius.circular(99))),
        child: Row(children: [
          Expanded(
            child: TextField(
              key: fieldKey,
              controller: controller,
              autofocus: true,
              style: const TextStyle(color: ink, fontSize: 14),
              decoration: InputDecoration.collapsed(hintText: hint, hintStyle: const TextStyle(color: inkFaint)),
              onSubmitted: (_) => onSend(),
            ),
          ),
          SendButton(key: sendKey, onPressed: onSend),
        ]),
      );
}

class SendButton extends StatelessWidget {
  const SendButton({super.key, required this.onPressed});
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => IconButton.filled(
        onPressed: onPressed,
        tooltip: 'send',
        icon: const Icon(Icons.arrow_forward_rounded, size: 18),
        style: IconButton.styleFrom(
          backgroundColor: phosphorAmber,
          foregroundColor: const Color(0xFF1A1408),
          fixedSize: const Size(34, 34),
          minimumSize: const Size(34, 34),
        ),
      );
}
