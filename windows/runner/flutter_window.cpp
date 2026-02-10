#include "flutter_window.h"

#include <cstring>
#include <optional>
#include <string>
#include <vector>

#include <windows.h>

#include <flutter/method_channel.h>
#include <flutter/standard_method_codec.h>

#include "flutter/generated_plugin_registrant.h"

namespace {

std::optional<std::string> ExtractTextArg(const flutter::EncodableValue* value) {
  if (!value) {
    return std::nullopt;
  }
  const auto* map = std::get_if<flutter::EncodableMap>(value);
  if (!map) {
    return std::nullopt;
  }
  auto it = map->find(flutter::EncodableValue("text"));
  if (it == map->end()) {
    return std::nullopt;
  }
  const auto* text = std::get_if<std::string>(&it->second);
  if (!text) {
    return std::nullopt;
  }
  return *text;
}

std::wstring Utf8ToWide(const std::string& text) {
  if (text.empty()) {
    return std::wstring();
  }
  int count = MultiByteToWideChar(CP_UTF8, 0, text.c_str(),
                                  static_cast<int>(text.size()), nullptr, 0);
  if (count <= 0) {
    return std::wstring();
  }
  std::wstring result(count, L'\0');
  MultiByteToWideChar(CP_UTF8, 0, text.c_str(),
                      static_cast<int>(text.size()), result.data(), count);
  return result;
}

bool SetClipboardText(const std::wstring& text) {
  if (!OpenClipboard(nullptr)) {
    return false;
  }
  EmptyClipboard();
  const size_t bytes = (text.size() + 1) * sizeof(wchar_t);
  HGLOBAL handle = GlobalAlloc(GMEM_MOVEABLE, bytes);
  if (!handle) {
    CloseClipboard();
    return false;
  }
  void* data = GlobalLock(handle);
  if (!data) {
    GlobalFree(handle);
    CloseClipboard();
    return false;
  }
  std::memcpy(data, text.c_str(), bytes);
  GlobalUnlock(handle);
  if (!SetClipboardData(CF_UNICODETEXT, handle)) {
    GlobalFree(handle);
    CloseClipboard();
    return false;
  }
  CloseClipboard();
  return true;
}

bool SendCtrlV() {
  INPUT inputs[4] = {};
  inputs[0].type = INPUT_KEYBOARD;
  inputs[0].ki.wVk = VK_CONTROL;
  inputs[1].type = INPUT_KEYBOARD;
  inputs[1].ki.wVk = 'V';
  inputs[2].type = INPUT_KEYBOARD;
  inputs[2].ki.wVk = 'V';
  inputs[2].ki.dwFlags = KEYEVENTF_KEYUP;
  inputs[3].type = INPUT_KEYBOARD;
  inputs[3].ki.wVk = VK_CONTROL;
  inputs[3].ki.dwFlags = KEYEVENTF_KEYUP;
  return SendInput(4, inputs, sizeof(INPUT)) == 4;
}

bool SendUnicodeText(const std::wstring& text) {
  if (text.empty()) {
    return true;
  }
  std::vector<INPUT> inputs;
  inputs.reserve(text.size() * 2);
  for (wchar_t ch : text) {
    INPUT down = {};
    down.type = INPUT_KEYBOARD;
    down.ki.wScan = ch;
    down.ki.dwFlags = KEYEVENTF_UNICODE;
    INPUT up = down;
    up.ki.dwFlags = KEYEVENTF_UNICODE | KEYEVENTF_KEYUP;
    inputs.push_back(down);
    inputs.push_back(up);
  }
  return SendInput(static_cast<UINT>(inputs.size()), inputs.data(),
                   sizeof(INPUT)) == inputs.size();
}

}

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

  input_channel_ = std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
      flutter_controller_->engine()->messenger(), "aiyi/input",
      &flutter::StandardMethodCodec::GetInstance());
  input_channel_->SetMethodCallHandler(
      [this](const auto& call, auto result) {
        const auto text = ExtractTextArg(call.arguments());
        if (!text) {
          result->Error("INVALID_ARGUMENTS", "参数无效");
          return;
        }
        const std::wstring wide = Utf8ToWide(*text);
        if (wide.empty() && !text->empty()) {
          result->Error("ENCODING", "UTF-8 转换失败");
          return;
        }
        if (call.method_name() == "pasteText") {
          if (!SetClipboardText(wide)) {
            result->Error("CLIPBOARD", "写入剪贴板失败");
            return;
          }
          if (!SendCtrlV()) {
            result->Error("INPUT", "发送粘贴失败");
            return;
          }
          result->Success();
          return;
        }
        if (call.method_name() == "typeText") {
          if (!SendUnicodeText(wide)) {
            result->Error("INPUT", "发送输入失败");
            return;
          }
          result->Success();
          return;
        }
        result->NotImplemented();
      });

  SetChildContent(flutter_controller_->view()->GetNativeWindow());

  flutter_controller_->engine()->SetNextFrameCallback([&]() {
    this->Show();
  });

  // Flutter can complete the first frame before the "show window" callback is
  // registered. The following call ensures a frame is pending to ensure the
  // window is shown. It is a no-op if the first frame hasn't completed yet.
  flutter_controller_->ForceRedraw();

  return true;
}

void FlutterWindow::OnDestroy() {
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
