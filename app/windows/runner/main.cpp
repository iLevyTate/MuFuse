#include <flutter/dart_project.h>
#include <flutter/flutter_view_controller.h>
#include <windows.h>

#include <algorithm>

#include "flutter_window.h"
#include "utils.h"

int APIENTRY wWinMain(_In_ HINSTANCE instance, _In_opt_ HINSTANCE prev,
                      _In_ wchar_t *command_line, _In_ int show_command) {
  // Attach to console when present (e.g., 'flutter run') or create a
  // new console when running with a debugger.
  if (!::AttachConsole(ATTACH_PARENT_PROCESS) && ::IsDebuggerPresent()) {
    CreateAndAttachConsole();
  }

  // Initialize COM, so that it is available for use in the library and/or
  // plugins.
  ::CoInitializeEx(nullptr, COINIT_APARTMENTTHREADED);

  flutter::DartProject project(L"data");

  std::vector<std::string> command_line_arguments =
      GetCommandLineArguments();
  // The strip starts this program again with --monitor for the monitor window (015 decision 13).
  const bool monitor =
      std::find(command_line_arguments.begin(), command_line_arguments.end(),
                "--monitor") != command_line_arguments.end();

  project.set_dart_entrypoint_arguments(std::move(command_line_arguments));

  FlutterWindow window(project);
  if (monitor) {
    // A normal, resizable window; it keeps the size it is given (no mufuse/window fitting).
    Win32Window::Point origin(60, 60);
    Win32Window::Size size(1280, 830);
    if (!window.Create(L"MuFuse monitor", origin, size)) {
      return EXIT_FAILURE;
    }
    window.SetQuitOnClose(true);
  } else {
    Win32Window::Point origin(10, 10);
    // A thin strip; the app grows the window for a check-in or the chat (mufuse/window).
    Win32Window::Size size(1040, 104);  // room for the line beside every pill and the window buttons (032)
    if (!window.Create(L"MuFuse strip", origin, size)) {
      return EXIT_FAILURE;
    }
    window.SetQuitOnClose(true);
    // Always on top of other windows, so the strip stays in sight at the desk.
    ::SetWindowPos(window.GetHandle(), HWND_TOPMOST, 0, 0, 0, 0,
                   SWP_NOMOVE | SWP_NOSIZE | SWP_NOACTIVATE);
  }

  ::MSG msg;
  while (::GetMessage(&msg, nullptr, 0, 0)) {
    ::TranslateMessage(&msg);
    ::DispatchMessage(&msg);
  }

  ::CoUninitialize();
  return EXIT_SUCCESS;
}
