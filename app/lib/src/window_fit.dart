// The window takes the height of its content (005d decision 6): about 64 px at rest, taller with a
// check-in or the chat. The runner listens on `mufuse/window` (windows/runner/flutter_window.cpp);
// where no runner does, the content fits inside the window it was opened at.

import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';

import 'mini_view.dart';

const windowChannel = MethodChannel('mufuse/window');

class WindowFit extends StatefulWidget {
  const WindowFit({super.key, required this.child, this.background = Colors.transparent, this.mini = false, this.miniView = MiniView.time});

  final Widget child;
  final Color background;
  final bool mini; // the strip made small (033): the window is asked to narrow, then to widen back
  final MiniView miniView; // what the pill shows (040), and so how wide it is

  @override
  State<WindowFit> createState() => _WindowFitState();
}

class _WindowFitState extends State<WindowFit> {
  bool _resizable = true; // until the runner shows it cannot
  double? _asked;

  @override
  void didUpdateWidget(WindowFit old) {
    super.didUpdateWidget(old);
    if (old.mini != widget.mini || (widget.mini && old.miniView != widget.miniView)) {
      // narrowed to the pill (or to its new width), or back to the width it had before (the
      // runner keeps that from the first narrowing)
      _call(widget.mini ? 'mini' : 'unmini', widget.mini ? miniWidthFor(widget.miniView) : null);
    }
  }

  Future<void> _call(String method, Object? argument) async {
    try {
      await windowChannel.invokeMethod<void>(method, argument);
    } on MissingPluginException {
      // no runner: the content stays as it is
    } on PlatformException {
      // an older runner without it
    }
  }

  Future<void> _fit(Size size) async {
    if (!_resizable || size.height == _asked) return;
    _asked = size.height;
    try {
      await windowChannel.invokeMethod<void>('setHeight', size.height);
    } on MissingPluginException {
      if (mounted) setState(() => _resizable = false);
    } on PlatformException {
      if (mounted) setState(() => _resizable = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_resizable) {
      return ColoredBox(color: widget.background, child: Align(alignment: Alignment.topCenter, child: widget.child));
    }
    // Laid out at its natural height, even when that is taller than the window is yet.
    return ColoredBox(
      color: widget.background,
      child: OverflowBox(
        alignment: Alignment.topCenter,
        minHeight: 0,
        maxHeight: 4000,
        child: _SizeReporter(onSize: _fit, child: widget.child),
      ),
    );
  }
}

/// Reports its child's size after each layout that changed it.
class _SizeReporter extends SingleChildRenderObjectWidget {
  const _SizeReporter({required this.onSize, required super.child});

  final void Function(Size size) onSize;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderSizeReporter(onSize);

  @override
  void updateRenderObject(BuildContext context, _RenderSizeReporter renderObject) => renderObject.onSize = onSize;
}

class _RenderSizeReporter extends RenderProxyBox {
  _RenderSizeReporter(this.onSize);

  void Function(Size size) onSize;
  Size? _last;

  @override
  void performLayout() {
    super.performLayout();
    if (size != _last) {
      _last = size;
      final reported = size;
      WidgetsBinding.instance.addPostFrameCallback((_) => onSize(reported));
    }
  }
}
