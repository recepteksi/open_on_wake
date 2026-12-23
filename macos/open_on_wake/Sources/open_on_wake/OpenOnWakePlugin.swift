import Cocoa
import FlutterMacOS

/// A login item (macOS 13 and later). A Mac that slept still has the app: it is brought to the
/// front when the Mac wakes.
public class OpenOnWakePlugin: NSObject, FlutterPlugin {
  /// Nil before macOS 13.
  var item: LoginItem? = .system()
  var toFront: () -> Void = {
    NSApp.unhide(nil)
    NSApp.activate(ignoringOtherApps: true)
    NSApp.windows.first { $0.canBecomeMain }?.makeKeyAndOrderFront(nil)
  }

  public static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(name: "open_on_wake", binaryMessenger: registrar.messenger)
    let plugin = OpenOnWakePlugin()
    registrar.addMethodCallDelegate(plugin, channel: channel)
    NSWorkspace.shared.notificationCenter.addObserver(
      plugin, selector: #selector(woke), name: NSWorkspace.didWakeNotification, object: nil)
  }

  @objc private func woke() {
    if item?.state() == .on { toFront() }
  }

  public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    guard let item else {
      result(call.method == "status" ? ["supported": false] : call.method == "disable" ? nil : false)
      return
    }
    switch call.method {
    case "enable":
      do {
        if item.state() != .on { try item.register() }
        result(nil)
      } catch {
        // Switched off by the user in the settings: `status` says so.
        result(item.state() == .waiting ? nil : Self.refused(error))
      }
    case "disable":
      item.unregister { error in
        DispatchQueue.main.async {
          // An item that was never on is an error to the system, not to us.
          if let error, item.state() != .off {
            result(Self.refused(error))
          } else {
            result(nil)
          }
        }
      }
    case "describe":
      result(nil)  // No notification here.
    case "status":
      result([
        "enabled": item.state() != .off,
        "allowed": item.state() != .waiting,
      ])
    case "requestPermission":
      let waits = item.state() == .waiting
      if waits { item.openSettings() }
      result(waits)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private static func refused(_ error: Error) -> FlutterError {
    FlutterError(code: "refused", message: error.localizedDescription, details: nil)
  }
}
