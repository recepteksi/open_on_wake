import Cocoa
import FlutterMacOS
import ServiceManagement

/// A login item (macOS 13 and later). A Mac that slept still has the app: it is brought to the
/// front when the Mac wakes.
public class OpenOnWakePlugin: NSObject, FlutterPlugin {
  public static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(name: "open_on_wake", binaryMessenger: registrar.messenger)
    let plugin = OpenOnWakePlugin()
    registrar.addMethodCallDelegate(plugin, channel: channel)
    NSWorkspace.shared.notificationCenter.addObserver(
      plugin, selector: #selector(woke), name: NSWorkspace.didWakeNotification, object: nil)
  }

  @objc private func woke() {
    guard #available(macOS 13, *), SMAppService.mainApp.status == .enabled else { return }
    NSApp.unhide(nil)
    NSApp.activate(ignoringOtherApps: true)
    NSApp.windows.first { $0.canBecomeMain }?.makeKeyAndOrderFront(nil)
  }

  public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    guard #available(macOS 13, *) else {
      result(call.method == "status" ? ["supported": false] : call.method == "disable" ? nil : false)
      return
    }
    let item = SMAppService.mainApp
    switch call.method {
    case "enable":
      do {
        if item.status != .enabled { try item.register() }
        result(nil)
      } catch {
        // Switched off by the user in the settings: `status` says so.
        result(
          item.status == .requiresApproval
            ? nil : FlutterError(code: "refused", message: error.localizedDescription, details: nil))
      }
    case "disable":
      item.unregister { _ in DispatchQueue.main.async { result(nil) } }
    case "describe":
      result(nil)  // No notification here.
    case "status":
      result([
        "enabled": item.status == .enabled || item.status == .requiresApproval,
        "allowed": item.status != .requiresApproval,
      ])
    case "requestPermission":
      guard item.status == .requiresApproval else {
        result(false)
        return
      }
      SMAppService.openSystemSettingsLoginItems()
      result(true)
    default:
      result(FlutterMethodNotImplemented)
    }
  }
}
