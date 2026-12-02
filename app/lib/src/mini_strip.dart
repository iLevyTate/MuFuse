// The strip made small (033): a floating pill with the mark, the signal dot and the session clock.
// Dragged, it moves the window; clicked, it opens the full strip again. The window takes its size
// (`mini` and `unmini` on `mufuse/window`, see window_fit.dart).

import 'package:flutter/material.dart';

import 'logo.dart';
import 'strip_bar.dart';
import 'strip_state.dart';
import 'theme.dart';
import 'window_controls.dart';

/// The pill's width in points: the window is asked for it when the strip is made small.
const miniWidth = 168.0;

class MiniStrip extends StatelessWidget {
  const MiniStrip({super.key, required this.state, required this.engineRunning, required this.onExpand});
  final StripState state;
  final bool engineRunning;
  final VoidCallback onExpand;

  @override
  Widget build(BuildContext context) => Tooltip(
        message: 'Click to open MuFuse · drag to move it',
        waitDuration: const Duration(milliseconds: 600),
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: GestureDetector(
            key: const Key('mini-strip'),
            behavior: HitTestBehavior.opaque,
            onTap: onExpand,
            onPanStart: (_) => windowDo('startDrag'),
            child: SizedBox(
              height: 44,
              child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                const MuLogo(size: 22),
                const SizedBox(width: 12),
                Container(
                  key: const Key('mini-dot'),
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: engineRunning ? qualityColour(state.quality) : inkFaint,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 9),
                Text(
                  engineRunning ? state.clock : '--:--',
                  style: const TextStyle(fontFamily: mono, fontSize: 15, color: ink, fontFeatures: [FontFeature.tabularFigures()]),
                ),
              ]),
            ),
          ),
        ),
      );
}
