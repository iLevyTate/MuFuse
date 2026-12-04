#ifndef RUNNER_FLUTTER_WINDOW_H_
#define RUNNER_FLUTTER_WINDOW_H_

#include <flutter/dart_project.h>
#include <flutter/flutter_view_controller.h>
#include <flutter/method_channel.h>

#include <memory>
#include <string>

#include "win32_window.h"

// A window that does nothing but host a Flutter view.
class FlutterWindow : public Win32Window {
 public:
  // Creates a new FlutterWindow hosting a Flutter view running |project|.
  explicit FlutterWindow(const flutter::DartProject& project);
  virtual ~FlutterWindow();

 protected:
  // Win32Window:
  bool OnCreate() override;
  void OnDestroy() override;
  LRESULT MessageHandler(HWND window, UINT const message, WPARAM const wparam,
                         LPARAM const lparam) noexcept override;

 private:
  // The project to run.
  flutter::DartProject project_;

  // The Flutter instance hosted by this window.
  std::unique_ptr<flutter::FlutterViewController> flutter_controller_;

  // `mufuse/window`: the app asks for the height of its content (005d decision 6).
  std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>> window_channel_;

  // The strip's outer width before it was made small (033); 0 while it is full size.
  int full_width_ = 0;

  // Sets the window's client height to |logical| pixels, keeping its place and width.
  void SetClientHeight(double logical);

  // 045: a Windows notification from the app's tray icon; the icon is added on the first one.
  void Notify(const std::wstring& title, const std::wstring& text);
  bool tray_icon_ = false;
};

#endif  // RUNNER_FLUTTER_WINDOW_H_
