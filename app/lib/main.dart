// The MuFuse desk app: the strip, a thin always-on-top window that talks only to `mufuse serve`;
// started again with `--monitor` it is the monitor window (015 decision 13), a second process
// that reads the same serve.json and talks to the same engine.
//
// Always-on-top and the opening size are set by each platform's runner (windows/runner/main.cpp,
// linux/runner/my_application.cc, macos/Runner/MainFlutterWindow.swift), with no plugin; on
// Windows the strip then takes the height of its content (src/window_fit.dart), and the monitor
// window, 1280 x 830 and resizable, does not.

import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';

import 'src/controller.dart';
import 'src/engine_launcher.dart';
import 'src/monitor_controller.dart';
import 'src/monitor_opener.dart';
import 'src/monitor_view.dart';
import 'src/strip_view.dart';
import 'src/window_fit.dart';

void main(List<String> args) {
  // The installed app starts its bundled engine when none is running (015 decision 31).
  final launcher = EngineLauncher();
  unawaited(launcher.ensure());
  if (args.contains('--monitor')) {
    // After Delete everything the engine has stopped and removed it all: the window closes too.
    final monitor = MonitorController(onForgotten: () => exit(0));
    monitor.run();
    runApp(MonitorApp(controller: monitor));
    return;
  }
  final controller = StripController();
  controller.run();
  // One monitor window (036): clicks while it starts are ignored; a later one brings it forward.
  final monitor = MonitorOpener(start: startMonitor);
  runApp(StripApp(
    controller: controller,
    onMonitor: monitor.open,
    // 045: Start again after Stop, where there is a bundled engine to start
    onStart: launcher.canStart ? () => unawaited(launcher.ensure(force: true)) : null,
  ));
}

/// Starts the monitor window: this same program again, with `--monitor`, on its own. When a
/// monitor window is already open, the runner brings that one to the front instead.
Future<void> startMonitor() async {
  await Process.start(Platform.resolvedExecutable, const ['--monitor'], mode: ProcessStartMode.detached);
}

class StripApp extends StatelessWidget {
  const StripApp({super.key, required this.controller, this.onMonitor, this.onStart});

  final StripController controller;
  final VoidCallback? onMonitor;
  final VoidCallback? onStart;

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'MuFuse strip',
        debugShowCheckedModeBanner: false,
        theme: stripTheme(),
        color: canvas,
        home: ListenableBuilder(
          listenable: controller,
          builder: (context, _) => WindowFit(
            background: canvas,
            mini: controller.mini,
            miniView: controller.miniView,
            child: StripView(
              state: controller.state,
              engineRunning: controller.engineRunning,
              error: controller.lastError,
              onCheckIn: controller.checkIn,
              onMark: controller.mark,
              onSnooze: controller.toggleSnooze,
              onAnswer: controller.answer,
              chatOpen: controller.chatOpen,
              onChat: controller.toggleChat,
              onAsk: controller.ask,
              onCloud: controller.setCloud,
              onTone: controller.setTone,
              onMonitor: onMonitor,
              onStop: controller.stop,
              onStart: onStart,
              onNotNow: controller.notNow,
              writing: controller.writing,
              onWrite: controller.toggleWrite,
              onSaveNote: controller.writeNote,
              mini: controller.mini,
              onMini: controller.toggleMini,
              miniView: controller.miniView,
              onMiniView: controller.setMiniView,
              onCardAction: controller.cardAction,
            ),
          ),
        ),
      );
}
