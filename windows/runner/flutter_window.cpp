#include "flutter_window.h"

#include <flutter/method_channel.h>
#include <flutter/standard_method_codec.h>

#include <optional>

#include "flutter/generated_plugin_registrant.h"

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

  flutter::MethodChannel<> presentation(
      flutter_controller_->engine()->messenger(), "eshadow/presentation",
      &flutter::StandardMethodCodec::GetInstance());
  presentation.SetMethodCallHandler([this](const auto& call, auto result) {
    if (call.method_name() != "setFullscreen") {
      result->NotImplemented();
      return;
    }
    const auto* enabled = std::get_if<bool>(call.arguments());
    if (enabled == nullptr) {
      result->Error("invalid_argument", "Expected a Boolean fullscreen state.");
    } else if (SetPresentationFullscreen(*enabled)) {
      result->Success();
    } else {
      result->Error("window_state", "Could not change fullscreen state.");
    }
  });

  flutter_controller_->engine()->SetNextFrameCallback([&]() {
    this->Show();
  });

  // Flutter can complete the first frame before the "show window" callback is
  // registered. The following call ensures a frame is pending to ensure the
  // window is shown. It is a no-op if the first frame hasn't completed yet.
  flutter_controller_->ForceRedraw();

  return true;
}

bool FlutterWindow::SetPresentationFullscreen(bool enabled) {
  if (enabled == (windowed_style_ != 0)) {
    return true;
  }

  HWND window = GetHandle();
  if (enabled) {
    MONITORINFO monitor{};
    monitor.cbSize = sizeof(monitor);
    windowed_placement_.length = sizeof(windowed_placement_);
    if (!GetWindowPlacement(window, &windowed_placement_) ||
        !GetMonitorInfo(MonitorFromWindow(window, MONITOR_DEFAULTTONEAREST),
                        &monitor)) {
      return false;
    }

    windowed_style_ = GetWindowLongPtr(window, GWL_STYLE);
    if (windowed_style_ == 0) {
      return false;
    }
    // Keep the saved show state while clearing the maximized frame.
    if (IsZoomed(window)) {
      ShowWindow(window, SW_RESTORE);
    }
    const LONG_PTR frame_styles = WS_OVERLAPPEDWINDOW | WS_MAXIMIZE;
    SetWindowLongPtr(window, GWL_STYLE, windowed_style_ & ~frame_styles);
    const RECT& screen = monitor.rcMonitor;
    if (SetWindowPos(window, HWND_TOP, screen.left, screen.top,
                     screen.right - screen.left, screen.bottom - screen.top,
                     SWP_FRAMECHANGED | SWP_NOOWNERZORDER | SWP_NOACTIVATE)) {
      return true;
    }
    SetPresentationFullscreen(false);
    return false;
  }

  SetWindowLongPtr(window, GWL_STYLE,
                   windowed_style_ & ~static_cast<LONG_PTR>(WS_MAXIMIZE));
  if (!SetWindowPlacement(window, &windowed_placement_) ||
      !SetWindowPos(window, nullptr, 0, 0, 0, 0,
                    SWP_NOMOVE | SWP_NOSIZE | SWP_NOZORDER | SWP_NOACTIVATE |
                        SWP_FRAMECHANGED)) {
    return false;
  }
  windowed_style_ = 0;
  return true;
}

void FlutterWindow::OnDestroy() {
  windowed_style_ = 0;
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
    case WM_FONTCHANGE:
      flutter_controller_->engine()->ReloadSystemFonts();
      break;
  }

  return Win32Window::MessageHandler(hwnd, message, wparam, lparam);
}
