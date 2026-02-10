import Cocoa
import FlutterMacOS
import ApplicationServices
import Carbon

class MainFlutterWindow: NSWindow {
  private enum InputError: Error {
    case notTrusted
    case invalidArguments
    case eventSourceUnavailable
  }

  private var lastExternalApp: NSRunningApplication?

  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    let windowFrame = self.frame
    self.contentViewController = flutterViewController
    self.setFrame(windowFrame, display: true)
    self.isOpaque = false
    self.hasShadow = false
    self.titleVisibility = .hidden
    self.titlebarAppearsTransparent = true
    self.styleMask.insert(.fullSizeContentView)
    self.isMovableByWindowBackground = true
    self.backgroundColor = NSColor.clear
    self.contentView?.wantsLayer = true
    self.contentView?.layer?.backgroundColor = NSColor.clear.cgColor
    self.contentView?.layer?.isOpaque = false
    flutterViewController.view.wantsLayer = true
    flutterViewController.view.layer?.backgroundColor = NSColor.clear.cgColor
    flutterViewController.view.layer?.isOpaque = false

    RegisterGeneratedPlugins(registry: flutterViewController)

    let channel = FlutterMethodChannel(
      name: "aiyi/input",
      binaryMessenger: flutterViewController.engine.binaryMessenger
    )
    let windowChannel = FlutterMethodChannel(
      name: "aiyi/window",
      binaryMessenger: flutterViewController.engine.binaryMessenger
    )
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self = self else {
        result(FlutterError(code: "WINDOW_RELEASED", message: "窗口已释放", details: nil))
        return
      }
      switch call.method {
      case "hasAccessibilityPermission":
        result(AXIsProcessTrusted())
      case "requestAccessibilityPermission":
        let options = [
          kAXTrustedCheckOptionPrompt.takeRetainedValue() as String: true
        ] as CFDictionary
        result(AXIsProcessTrustedWithOptions(options))
      case "pasteText":
        do {
          let text = try self.extractText(call.arguments)
          try self.pasteText(text)
          result(nil)
        } catch {
          result(self.flutterError(from: error))
        }
      case "typeText":
        do {
          let text = try self.extractText(call.arguments)
          try self.typeText(text)
          result(nil)
        } catch {
          result(self.flutterError(from: error))
        }
      default:
        result(FlutterMethodNotImplemented)
      }
    }

    // Track the last non-aiyi frontmost app, so we can re-activate it before
    // posting CGEvents (otherwise clicks on the floating window make aiyi
    // frontmost and injected text goes to the wrong place).
    NSWorkspace.shared.notificationCenter.addObserver(
      forName: NSWorkspace.didActivateApplicationNotification,
      object: nil,
      queue: .main
    ) { [weak self] notification in
      guard let self = self else { return }
      guard let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication else {
        return
      }
      if app.bundleIdentifier == Bundle.main.bundleIdentifier {
        return
      }
      self.lastExternalApp = app
    }
    windowChannel.setMethodCallHandler { [weak self] call, result in
      guard let self = self else {
        result(FlutterError(code: "WINDOW_RELEASED", message: "窗口已释放", details: nil))
        return
      }
      switch call.method {
      case "setCornerRadius":
        let radius = call.arguments as? Double ?? 0
        self.contentView?.wantsLayer = true
        self.contentView?.layer?.cornerRadius = radius
        if #available(macOS 11.0, *) {
          self.contentView?.layer?.cornerCurve = .continuous
        }
        self.contentView?.layer?.allowsEdgeAntialiasing = true
        self.contentView?.layer?.masksToBounds = radius > 0

        flutterViewController.view.wantsLayer = true
        if #available(macOS 11.0, *) {
          flutterViewController.view.layer?.cornerCurve = .continuous
        }
        flutterViewController.view.layer?.allowsEdgeAntialiasing = true
        // Force layer refresh to ensure transparency is applied
        self.contentView?.layer?.setNeedsDisplay()
        flutterViewController.view.layer?.setNeedsDisplay()
        result(nil)
      default:
        result(FlutterMethodNotImplemented)
      }
    }

    super.awakeFromNib()
  }

  private func extractText(_ arguments: Any?) throws -> String {
    guard let args = arguments as? [String: Any], let text = args["text"] as? String else {
      throw InputError.invalidArguments
    }
    return text
  }

  private func ensureTrusted() throws {
    let options = [
      kAXTrustedCheckOptionPrompt.takeRetainedValue() as String: true
    ] as CFDictionary
    if !AXIsProcessTrustedWithOptions(options) {
      throw InputError.notTrusted
    }
  }

  private func activateLastExternalAppIfNeeded() {
    guard let app = lastExternalApp else {
      return
    }
    // Best-effort: bring target back to front before posting key events.
    app.activate(options: [.activateIgnoringOtherApps, .activateAllWindows])
    // Give macOS a moment to switch focus.
    usleep(50_000)
  }

  private func pasteText(_ text: String) throws {
    try ensureTrusted()
    activateLastExternalAppIfNeeded()
    let pasteboard = NSPasteboard.general
    pasteboard.clearContents()
    pasteboard.setString(text, forType: .string)
    try sendCommandV()
  }

  private func typeText(_ text: String) throws {
    try ensureTrusted()
    activateLastExternalAppIfNeeded()
    guard let source = CGEventSource(stateID: .combinedSessionState) else {
      throw InputError.eventSourceUnavailable
    }
    let utf16 = Array(text.utf16)
    guard let keyDown = CGEvent(keyboardEventSource: source, virtualKey: 0, keyDown: true),
          let keyUp = CGEvent(keyboardEventSource: source, virtualKey: 0, keyDown: false) else {
      throw InputError.eventSourceUnavailable
    }
    utf16.withUnsafeBufferPointer { buffer in
      keyDown.keyboardSetUnicodeString(stringLength: buffer.count, unicodeString: buffer.baseAddress)
      keyUp.keyboardSetUnicodeString(stringLength: buffer.count, unicodeString: buffer.baseAddress)
    }
    keyDown.post(tap: .cghidEventTap)
    keyUp.post(tap: .cghidEventTap)
  }

  private func sendCommandV() throws {
    guard let source = CGEventSource(stateID: .combinedSessionState) else {
      throw InputError.eventSourceUnavailable
    }
    let keyCode = CGKeyCode(kVK_ANSI_V)
    guard let keyDown = CGEvent(keyboardEventSource: source, virtualKey: keyCode, keyDown: true),
          let keyUp = CGEvent(keyboardEventSource: source, virtualKey: keyCode, keyDown: false) else {
      throw InputError.eventSourceUnavailable
    }
    keyDown.flags = .maskCommand
    keyUp.flags = .maskCommand
    keyDown.post(tap: .cghidEventTap)
    keyUp.post(tap: .cghidEventTap)
  }

  private func flutterError(from error: Error) -> FlutterError {
    if let inputError = error as? InputError {
      switch inputError {
      case .notTrusted:
        return FlutterError(code: "NOT_TRUSTED", message: "缺少辅助功能权限", details: nil)
      case .invalidArguments:
        return FlutterError(code: "INVALID_ARGUMENTS", message: "参数无效", details: nil)
      case .eventSourceUnavailable:
        return FlutterError(code: "EVENT_SOURCE", message: "无法创建事件源", details: nil)
      }
    }
    return FlutterError(code: "UNKNOWN", message: "未知错误", details: nil)
  }
}
