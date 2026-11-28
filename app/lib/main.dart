// The MuFuse desk strip: a thin always-on-top window that talks only to `mufuse serve`.
//
// Always-on-top and the opening size are set by each platform's runner (windows/runner/main.cpp,
// linux/runner/my_application.cc, macos/Runner/MainFlutterWindow.swift), with no plugin; on
// Windows the window then takes the height of its content (src/window_fit.dart).

import 'package:flutter/material.dart';

import 'src/controller.dart';
import 'src/strip_view.dart';
import 'src/window_fit.dart';

void main() {
  final controller = StripController();
  controller.run();
  runApp(StripApp(controller: controller));
}

class StripApp extends StatelessWidget {
  const StripApp({super.key, required this.controller});

  final StripController controller;

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'MuFuse strip',
        debugShowCheckedModeBanner: false,
        theme: stripTheme(),
        color: canvas,
        home: WindowFit(
          background: canvas,
          child: ListenableBuilder(
            listenable: controller,
            builder: (context, _) => StripView(
              state: controller.state,
              engineRunning: controller.engineRunning,
              error: controller.lastError,
              onCheckIn: controller.checkIn,
              onMark: controller.mark,
              onSnooze: controller.snooze,
              onAnswer: controller.answer,
              chatOpen: controller.chatOpen,
              onChat: controller.toggleChat,
              onAsk: controller.ask,
              onCloud: controller.setCloud,
            ),
          ),
        ),
      );
}
