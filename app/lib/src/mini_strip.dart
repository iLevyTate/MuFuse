// The strip made small (033): a floating pill with the mark, the signal dot and, as the wearer
// chooses (040), the session clock, the activity line or both. Dragged, it moves the window;
// clicked, it opens the full strip again; right-clicked, it shows the next view (043: a menu opened
// inside the pill's own small window and was clipped). The window takes its size (`mini` and
// `unmini` on `mufuse/window`, see window_fit.dart).

import 'package:material_ui/material_ui.dart';

import 'horizon.dart';
import 'logo.dart';
import 'mini_view.dart';
import 'strip_bar.dart';
import 'strip_state.dart';
import 'theme.dart';
import 'window_controls.dart';

export 'mini_view.dart';

/// The pill's width with the clock only (033); other views: `miniWidthFor`.
final miniWidth = miniWidthFor(MiniView.time);

class MiniStrip extends StatelessWidget {
  const MiniStrip({super.key, required this.state, required this.engineRunning, required this.onExpand, this.view = MiniView.time, this.onView});
  final StripState state;
  final bool engineRunning;
  final VoidCallback onExpand;
  final MiniView view;
  final void Function(MiniView view)? onView; // right-click does nothing when null

  @override
  Widget build(BuildContext context) {
    final line = view != MiniView.time;
    final time = view != MiniView.line;
    return Tooltip(
      message: onView == null ? 'Click to open MuFuse · drag to move it' : 'Click to open MuFuse · drag to move it · right-click to change what it shows',
      waitDuration: const Duration(milliseconds: 600),
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          key: const Key('mini-strip'),
          behavior: HitTestBehavior.opaque,
          onTap: onExpand,
          onSecondaryTap: onView == null ? null : () => onView!(nextMiniView(view)),
          onPanStart: (_) => windowDo('startDrag'),
          child: SizedBox(
            height: 44,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const MuLogo(size: 22),
                const SizedBox(width: 12),
                Container(
                  key: const Key('mini-dot'),
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(color: engineRunning ? qualityColour(state.quality) : inkFaint, shape: BoxShape.circle),
                ),
                if (line) ...[
                  const SizedBox(width: 10),
                  SizedBox(
                    key: const Key('mini-line'),
                    width: 110,
                    height: 22,
                    child: Horizon(started: state.started, now: state.now, moments: state.moments),
                  ),
                ],
                if (time) ...[
                  const SizedBox(width: 9),
                  Text(
                    engineRunning ? state.clock : '--:--',
                    key: const Key('mini-time'),
                    style: const TextStyle(fontFamily: mono, fontSize: 15, color: ink, fontFeatures: [FontFeature.tabularFigures()]),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
