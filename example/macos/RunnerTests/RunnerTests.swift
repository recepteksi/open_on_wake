import Cocoa
import FlutterMacOS
import ServiceManagement
import Testing

@testable import open_on_wake

/// The Mac's own login items are never touched: `system` stands in for them.
@MainActor @Suite(.serialized)
final class RunnerTests {
  let plugin = OpenOnWakePlugin()
  var state = LoginItem.State.off
  var error: Error?
  var calls: [String] = []

  init() {
    plugin.item = LoginItem(
      state: { self.state },
      register: {
        self.calls.append("register")
        if let e = self.error { throw e }
        self.state = .on
      },
      unregister: { done in
        self.calls.append("unregister")
        if self.error == nil { self.state = .off }
        done(self.error)
      },
      openSettings: { self.calls.append("settings") })
  }

  func ask(_ method: String) async -> Any? {
    await withCheckedContinuation { c in
      plugin.handle(FlutterMethodCall(methodName: method, arguments: nil)) {
        c.resume(returning: $0)
      }
    }
  }

  func status() async -> [Bool?] {
    let s = await ask("status") as? [String: Bool]
    return [s?["enabled"], s?["allowed"]]
  }

  @Test func onAndOff() async {
    #expect(await status() == [false, true])
    #expect(await ask("enable") == nil)
    #expect(await ask("enable") == nil)
    #expect(await status() == [true, true])
    #expect(await ask("requestPermission") as? Bool == false)
    #expect(await ask("disable") == nil)
    #expect(await status() == [false, true])
    #expect(calls == ["register", "unregister"])
    #expect(await ask("describe") == nil)
    #expect(await ask("sing") as? NSObject == FlutterMethodNotImplemented)
  }

  @Test func switchedOffInTheSettings() async {
    state = .waiting
    error = CocoaError(.featureUnsupported)
    #expect(await ask("enable") == nil)
    #expect(await status() == [true, false])
    #expect(await ask("requestPermission") as? Bool == true)
    #expect(calls == ["register", "settings"])
  }

  @Test func aRefusalIsToldAndNotHidden() async {
    error = CocoaError(.featureUnsupported)
    #expect((await ask("enable") as? FlutterError)?.code == "refused")
    #expect(await ask("disable") == nil)  // It was never on.
    state = .on
    #expect((await ask("disable") as? FlutterError)?.code == "refused")
  }

  @Test func aMacBefore13CannotDoIt() async {
    plugin.item = nil
    #expect(await ask("status") as? [String: Bool] == ["supported": false])
    #expect(await ask("disable") == nil)
    #expect(await ask("enable") as? Bool == false)
  }

  @Test func theAppComesToTheFrontWhenTheMacWakes() {
    var front = 0
    let own = plugin.toFront
    plugin.toFront = {
      front += 1
      own()
    }
    for (s, times) in [(LoginItem.State.off, 0), (.waiting, 0), (.on, 1)] {
      state = s
      plugin.perform(Selector(("woke")))
      #expect(front == times)
    }
  }

  @Test func theSystemsWordsForIt() {
    guard #available(macOS 13, *) else { return }
    #expect(LoginItem.state(.enabled) == .on)
    #expect(LoginItem.state(.requiresApproval) == .waiting)
    #expect(LoginItem.state(.notRegistered) == .off)
    #expect(LoginItem.state(.notFound) == .off)
    #expect(LoginItem.system()?.state() != nil)
  }

  /// Opens a window: only on a computer nobody sits at.
  @Test(.enabled(if: ProcessInfo.processInfo.environment["CI"] != nil))
  func theSettingsOpen() {
    LoginItem.system()?.openSettings()
  }
}
