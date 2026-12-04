#include "flutter_window.h"

#include <dwmapi.h>
#include <flutter/standard_method_codec.h>
#include <shellapi.h>

#include <cmath>
#include <optional>
#include <string>

#include "flutter/generated_plugin_registrant.h"
#include "resource.h"

namespace {

std::wstring Wide(const std::string& utf8) {
  if (utf8.empty()) return std::wstring();
  const int n = MultiByteToWideChar(CP_UTF8, 0, utf8.data(), static_cast<int>(utf8.size()), nullptr, 0);
  std::wstring out(n, L'\0');
  MultiByteToWideChar(CP_UTF8, 0, utf8.data(), static_cast<int>(utf8.size()), out.data(), n);
  return out;
}

std::string Field(const flutter::EncodableValue* arguments, const char* key) {
  const auto* map = std::get_if<flutter::EncodableMap>(arguments);
  if (map == nullptr) return std::string();
  const auto it = map->find(flutter::EncodableValue(key));
  if (it == map->end()) return std::string();
  const auto* text = std::get_if<std::string>(&it->second);
  return text == nullptr ? std::string() : *text;
}

}  // namespace

FlutterWindow::FlutterWindow(const flutter::DartProject& project)
    : project_(project) {}

FlutterWindow::~FlutterWindow() {}

bool FlutterWindow::OnCreate() {
  if (!Win32Window::OnCreate()) {
    return false;
  }

  RECT frame = GetClientArea();

  // The size here must match the window dimensions to avoid unnecessary surface
  // creation / destruction in the startup path.
  flutter_controller_ = std::make_unique<flutter::FlutterViewController>(
      frame.right - frame.left, frame.bottom - frame.top, project_);
  // Ensure that basic setup of the controller was successful.
  if (!flutter_controller_->engine() || !flutter_controller_->view()) {
    return false;
  }
  RegisterPlugins(flutter_controller_->engine());
  SetChildContent(flutter_controller_->view()->GetNativeWindow());

  window_channel_ = std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
      flutter_controller_->engine()->messenger(), "mufuse/window",
      &flutter::StandardMethodCodec::GetInstance());
  window_channel_->SetMethodCallHandler(
      [this](const flutter::MethodCall<flutter::EncodableValue>& call,
             std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result) {
        const auto& method = call.method_name();
        HWND window = GetHandle();
        // The window's own bar is drawn by Flutter (029): it moves, shrinks, grows and closes the
        // window through these.
        if (method == "startDrag") {
          ReleaseCapture();
          SendMessage(window, WM_NCLBUTTONDOWN, HTCAPTION, 0);
          result->Success();
          return;
        }
        if (method == "minimize") {
          ShowWindow(window, SW_MINIMIZE);
          result->Success();
          return;
        }
        if (method == "toggleMaximize") {
          ShowWindow(window, IsZoomed(window) ? SW_RESTORE : SW_MAXIMIZE);
          result->Success();
          return;
        }
        // The strip made small (033): narrow to the pill, remembering the width to come back to.
        if (method == "mini") {
          const auto* width = std::get_if<double>(call.arguments());
          RECT outer, client;
          if (width != nullptr && GetWindowRect(window, &outer) && GetClientRect(window, &client)) {
            if (full_width_ == 0) full_width_ = outer.right - outer.left;
            const double scale = GetDpiForWindow(window) / 96.0;
            const int frame = (outer.right - outer.left) - (client.right - client.left);
            SetWindowPos(window, nullptr, 0, 0, static_cast<int>(std::ceil(*width * scale)) + frame,
                         outer.bottom - outer.top, SWP_NOMOVE | SWP_NOZORDER | SWP_NOACTIVATE);
          }
          result->Success();
          return;
        }
        if (method == "unmini") {
          RECT outer;
          if (full_width_ > 0 && GetWindowRect(window, &outer)) {
            SetWindowPos(window, nullptr, 0, 0, full_width_, outer.bottom - outer.top,
                         SWP_NOMOVE | SWP_NOZORDER | SWP_NOACTIVATE);
          }
          full_width_ = 0;
          result->Success();
          return;
        }
        // 045: the headband found, off a while, or back, as a Windows notification: a balloon from
        // a tray icon, added on the first one and removed with the window.
        if (method == "notify") {
          Notify(Wide(Field(call.arguments(), "title")), Wide(Field(call.arguments(), "text")));
          result->Success();
          return;
        }
        if (method == "close") {
          PostMessage(window, WM_CLOSE, 0, 0);
          result->Success();
          return;
        }
        const auto* height = std::get_if<double>(call.arguments());
        if (method != "setHeight") {
          result->NotImplemented();
        } else if (height == nullptr || !(*height > 0)) {
          result->Error("bad-height", "setHeight takes a positive number");
        } else {
          SetClientHeight(*height);
          result->Success();
        }
      });

  // The title bar in the strip's own colours (Windows 11; older versions ignore these).
  const COLORREF caption = RGB(0x11, 0x13, 0x15);  // canvas, app/lib/src/theme.dart
  const COLORREF text = RGB(0xA3, 0x9C, 0x90);     // inkSoft
  DwmSetWindowAttribute(GetHandle(), 35 /* DWMWA_CAPTION_COLOR */, &caption, sizeof(caption));
  DwmSetWindowAttribute(GetHandle(), 34 /* DWMWA_BORDER_COLOR */, &caption, sizeof(caption));
  DwmSetWindowAttribute(GetHandle(), 36 /* DWMWA_TEXT_COLOR */, &text, sizeof(text));
  // Rounded corners on the strip and the monitor window alike (028; Windows 11, older ignore it).
  const DWORD round = 2;  // DWMWCP_ROUND
  DwmSetWindowAttribute(GetHandle(), 33 /* DWMWA_WINDOW_CORNER_PREFERENCE */, &round, sizeof(round));
  // No title bar (029): WM_NCCALCSIZE below gives its room to Flutter; the frame stays, so Windows
  // still rounds the corners, draws the shadow, and lets the sides and bottom resize.
  SetWindowPos(GetHandle(), nullptr, 0, 0, 0, 0, SWP_FRAMECHANGED | SWP_NOMOVE | SWP_NOSIZE | SWP_NOZORDER | SWP_NOACTIVATE);

  flutter_controller_->engine()->SetNextFrameCallback([&]() {
    this->Show();
  });

  // Flutter can complete the first frame before the "show window" callback is
  // registered. The following call ensures a frame is pending to ensure the
  // window is shown. It is a no-op if the first frame hasn't completed yet.
  flutter_controller_->ForceRedraw();

  return true;
}

void FlutterWindow::SetClientHeight(double logical) {
  HWND window = GetHandle();
  RECT outer, client;
  if (!GetWindowRect(window, &outer) || !GetClientRect(window, &client)) {
    return;
  }
  const double scale = GetDpiForWindow(window) / 96.0;
  const int frame = (outer.bottom - outer.top) - (client.bottom - client.top);
  const int height = static_cast<int>(std::ceil(logical * scale)) + frame;
  if (height == outer.bottom - outer.top) {
    return;
  }
  SetWindowPos(window, nullptr, 0, 0, outer.right - outer.left, height,
               SWP_NOMOVE | SWP_NOZORDER | SWP_NOACTIVATE);
}

void FlutterWindow::Notify(const std::wstring& title, const std::wstring& text) {
  NOTIFYICONDATAW icon = {};
  icon.cbSize = sizeof(icon);
  icon.hWnd = GetHandle();
  icon.uID = 1;
  icon.uFlags = NIF_ICON | NIF_TIP | NIF_INFO;
  icon.hIcon = LoadIcon(GetModuleHandle(nullptr), MAKEINTRESOURCE(IDI_APP_ICON));
  wcsncpy_s(icon.szTip, L"MuFuse", _TRUNCATE);
  wcsncpy_s(icon.szInfoTitle, title.c_str(), _TRUNCATE);
  wcsncpy_s(icon.szInfo, text.c_str(), _TRUNCATE);
  icon.dwInfoFlags = NIIF_INFO | NIIF_RESPECT_QUIET_TIME;
  if (!tray_icon_) {
    tray_icon_ = Shell_NotifyIconW(NIM_ADD, &icon) != FALSE;
    icon.uVersion = NOTIFYICON_VERSION_4;
    if (tray_icon_) Shell_NotifyIconW(NIM_SETVERSION, &icon);
  } else {
    Shell_NotifyIconW(NIM_MODIFY, &icon);
  }
}

void FlutterWindow::OnDestroy() {
  if (tray_icon_) {
    NOTIFYICONDATAW icon = {};
    icon.cbSize = sizeof(icon);
    icon.hWnd = GetHandle();
    icon.uID = 1;
    Shell_NotifyIconW(NIM_DELETE, &icon);
    tray_icon_ = false;
  }
  window_channel_ = nullptr;
  if (flutter_controller_) {
    flutter_controller_ = nullptr;
  }

  Win32Window::OnDestroy();
}

LRESULT
FlutterWindow::MessageHandler(HWND hwnd, UINT const message,
                              WPARAM const wparam,
                              LPARAM const lparam) noexcept {
  // Give Flutter, including plugins, an opportunity to handle window messages.
  if (flutter_controller_) {
    std::optional<LRESULT> result =
        flutter_controller_->HandleTopLevelWindowProc(hwnd, message, wparam,
                                                      lparam);
    if (result) {
      return *result;
    }
  }

  switch (message) {
    case WM_NCCALCSIZE:
      if (wparam == TRUE) {
        // The usual frame on the left, right and bottom; nothing for the title bar on top. A
        // maximised window's frame lies off the screen, so its top is kept in by the same amount.
        auto* params = reinterpret_cast<NCCALCSIZE_PARAMS*>(lparam);
        const LONG top = params->rgrc[0].top;
        const LRESULT done = DefWindowProc(hwnd, message, wparam, lparam);
        const UINT dpi = GetDpiForWindow(hwnd);
        const int inset = IsZoomed(hwnd) ? GetSystemMetricsForDpi(SM_CYFRAME, dpi) +
                                               GetSystemMetricsForDpi(SM_CXPADDEDBORDER, dpi)
                                         : 0;
        params->rgrc[0].top = top + inset;
        return done;
      }
      break;
    case WM_FONTCHANGE:
      flutter_controller_->engine()->ReloadSystemFonts();
      break;
  }

  return Win32Window::MessageHandler(hwnd, message, wparam, lparam);
}
