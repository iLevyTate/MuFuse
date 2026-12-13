// The windows' own bars (029): there is no system title bar, so the strip's bar and the monitor
// window's top bar move the window when dragged by an empty part, and carry small minimise,
// maximise and close buttons. The runner does the work (`mufuse/window`, flutter_window.cpp);
// where there is no runner (tests, other systems) the calls do nothing.

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import 'monitor_paint.dart';
import 'theme.dart';
import 'window_fit.dart';

/// Ask the runner to do `method` to the window; nothing when there is no runner.
Future<void> windowDo(String method) async {
  try {
    await windowChannel.invokeMethod<void>(method);
  } on MissingPluginException {
    // no runner
  } on PlatformException {
    // an older runner without it
  }
}

/// 045: a desktop notification (on Windows the runner's tray balloon); nothing without a runner.
Future<void> windowNotify(String text) async {
  try {
    await windowChannel.invokeMethod<void>('notify', {'title': 'MuFuse', 'text': text});
  } on MissingPluginException {
    // no runner
  } on PlatformException {
    // an older runner without it
  }
}

/// A bar that moves the window when dragged by an empty part; buttons and text in it work as
/// before. With `maximize`, a double click on an empty part maximises and restores.
class WindowDrag extends StatelessWidget {
  const WindowDrag({super.key, required this.child, this.maximize = true});
  final Widget child;
  final bool maximize;

  @override
  Widget build(BuildContext context) => Stack(children: [
        Positioned.fill(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () {}, // a click is not a drag: only moving the pointer moves the window
            onPanStart: (_) => windowDo('startDrag'),
            onDoubleTap: maximize ? () => windowDo('toggleMaximize') : null,
          ),
        ),
        child,
      ]);
}

/// Minimise, maximise (the monitor window only) and close, quiet until pointed at.
class WindowButtons extends StatelessWidget {
  const WindowButtons({super.key, this.maximize = true});
  final bool maximize;

  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        _WindowButton(key: const Key('window-minimize'), icon: Icons.remove_rounded, tip: 'Minimise', onTap: () => windowDo('minimize')),
        if (maximize)
          _WindowButton(key: const Key('window-maximize'), icon: Icons.crop_square_rounded, tip: 'Maximise', onTap: () => windowDo('toggleMaximize')),
        _WindowButton(key: const Key('window-close'), icon: Icons.close_rounded, tip: 'Close', onTap: () => windowDo('close')),
      ]);
}

class _WindowButton extends StatefulWidget {
  const _WindowButton({super.key, required this.icon, required this.tip, required this.onTap});
  final IconData icon;
  final String tip;
  final VoidCallback onTap;

  @override
  State<_WindowButton> createState() => _WindowButtonState();
}

class _WindowButtonState extends State<_WindowButton> {
  bool _over = false;

  @override
  Widget build(BuildContext context) => Tooltip(
        message: widget.tip,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          onEnter: (_) => setState(() => _over = true),
          onExit: (_) => setState(() => _over = false),
          child: GestureDetector(
            onTap: widget.onTap,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 120),
              width: 34,
              height: 30,
              margin: const EdgeInsets.only(left: 2),
              decoration: BoxDecoration(color: _over ? paper(.10) : null, borderRadius: BorderRadius.circular(8)),
              child: Icon(widget.icon, size: 16, color: _over ? ink : inkSoft),
            ),
          ),
        ),
      );
}
