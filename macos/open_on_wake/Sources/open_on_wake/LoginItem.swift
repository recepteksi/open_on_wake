import ServiceManagement

/// The app among the Mac's login items; replaced in tests.
struct LoginItem {
  enum State {
    case on
    /// The user switched it off in the settings, or has yet to agree.
    case waiting
    case off
  }

  var state: () -> State
  var register: () throws -> Void
  var unregister: (@escaping (Error?) -> Void) -> Void
  var openSettings: () -> Void

  static func system() -> LoginItem? {
    guard #available(macOS 13, *) else { return nil }
    let app = SMAppService.mainApp
    return LoginItem(
      state: { state(app.status) },
      register: app.register,
      unregister: app.unregister(completionHandler:),
      openSettings: SMAppService.openSystemSettingsLoginItems)
  }

  @available(macOS 13, *)
  static func state(_ s: SMAppService.Status) -> State {
    switch s {
    case .enabled: return .on
    case .requiresApproval: return .waiting
    default: return .off
    }
  }
}
