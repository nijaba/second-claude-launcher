import AppKit
import SetupCore

/// The link router's hands (docs/design.md, "Link router"): who runs, who was used last, and giving a link to a process. It
/// keeps no log, and never shows a link or passes one to another program: a link can hold a sign-in code (D26).
@MainActor final class LinkDesk: LinkServices {
  var signIn = "ask"
  private(set) var lastUsed: Int?
  private(set) var waiting = 0
  var busy: Bool { waiting > 0 }
  /// Told once each time another app takes the links
  var takenByAnother: (() -> Void)?

  private let runner: ScriptRunner
  private var last: Task<Void, Never>?
  private var timer: Timer?
  private var observer: NSObjectProtocol?
  private var wasTaken = false

  private static let claude = "com.anthropic.claudefordesktop"
  private static let claudeApp = URL(filePath: "/Applications/Claude.app")
  private static let probe = URL(string: "claude://x")!

  init(runner: ScriptRunner) { self.runner = runner }

  // MARK: Keeping claude:// (D24)

  func start() {
    guard timer == nil else { return }
    observer = NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main) { [weak self] n in
      let app = n.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
      let pid = app?.bundleIdentifier == Self.claude ? app.map { Int($0.processIdentifier) } : nil
      MainActor.assumeIsolated { if let pid { self?.lastUsed = pid } }
    }
    let new = Timer(timeInterval: 2, repeats: true) { [weak self] _ in MainActor.assumeIsolated { self?.keep() } }
    new.tolerance = 0.3
    RunLoop.main.add(new, forMode: .common)
    timer = new
    keep()
  }

  func stop() {
    timer?.invalidate()
    timer = nil
    if let observer { NSWorkspace.shared.notificationCenter.removeObserver(observer) }
    observer = nil
    lastUsed = nil
  }

  private var handler: String {
    NSWorkspace.shared.urlForApplication(toOpen: Self.probe).flatMap { Bundle(url: $0)?.bundleIdentifier } ?? ""
  }

  private func keep() {
    // Turned off a moment ago: router.sh gives them back, so they aren't taken again
    guard BackgroundSettings(loginItem: FileManager.default.contents(atPath: BackgroundSettings.loginItem(home: User.home))).links else { return }
    let now = handler
    if LinkRouter.takesBack(from: now) { setHandler(Bundle.main.bundleIdentifier ?? "") }
    let taken = !now.isEmpty && now != Self.claude && now != Bundle.main.bundleIdentifier
    if taken, !wasTaken { takenByAnother?() }
    wasTaken = taken
  }

  func giveBack() { if handler == Bundle.main.bundleIdentifier { setHandler(Self.claude) } }

  private func setHandler(_ id: String) { LSSetDefaultHandlerForURLScheme("claude" as CFString, id as CFString) }

  // MARK: One link after the other

  func route(_ link: String) async {
    waiting += 1
    defer { waiting -= 1 }
    let before = last
    let mine = Task {
      await before?.value
      await LinkRouter(self).route(link)
    }
    last = mine
    await mine.value
  }

  private struct Failure: Error {}

  func claudes() async throws -> [RunningClaude] {
    let result = try await runner.run(ScriptCall("lib/copies.zsh"))
    guard result.code == 0 else { throw Failure() }
    return RunningClaude.list(result.output)
  }

  func front(of pids: [Int]) -> Int? {
    let windows = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]]
    return windows?.lazy.filter { $0[kCGWindowLayer as String] as? Int == 0 }.compactMap { $0[kCGWindowOwnerPID as String] as? Int }
      .first { pids.contains($0) }
  }

  func has(_ session: String, _ claude: RunningClaude) -> Bool { SessionFiles.folder(claude.folder, has: session) }
  func mainHas(_ session: String) -> Bool { SessionFiles.folder(User.home + "/Library/Application Support/Claude", has: session) }

  func send(_ link: String, to pid: Int) throws {
    // The event macOS itself sends for a link
    let event = NSAppleEventDescriptor(eventClass: AEEventClass(kInternetEventClass), eventID: AEEventID(kAEGetURL),
                                       targetDescriptor: NSAppleEventDescriptor(processIdentifier: pid_t(pid)),
                                       returnID: AEReturnID(kAutoGenerateReturnID), transactionID: AETransactionID(kAnyTransactionID))
    event.setParam(NSAppleEventDescriptor(string: link), forKeyword: AEKeyword(keyDirectObject))
    try post(event)
  }

  private func post(_ event: NSAppleEventDescriptor) throws {
    // Without a question from macOS in the middle of a link: it fails instead
    let quietly = NSAppleEventDescriptor.SendOptions(rawValue: UInt(kAEDoNotPromptForUserConsent))
    _ = try event.sendEvent(options: [.noReply, quietly], timeout: 5)
  }

  /// A link alone can leave the copy behind, if its window is closed or in another Space (D29)
  func show(_ pid: Int) throws {
    // The event macOS sends when the Dock icon of a running app is clicked
    let event = NSAppleEventDescriptor(eventClass: AEEventClass(kCoreEventClass), eventID: AEEventID(kAEReopenApplication),
                                       targetDescriptor: NSAppleEventDescriptor(processIdentifier: pid_t(pid)),
                                       returnID: AEReturnID(kAutoGenerateReturnID), transactionID: AETransactionID(kAnyTransactionID))
    defer { NSRunningApplication(processIdentifier: pid_t(pid))?.activate(options: [.activateAllWindows, .activateIgnoringOtherApps]) }
    try post(event)
  }

  func openMain(_ link: String) throws {
    guard let url = URL(string: link) else { throw Failure() }
    NSWorkspace.shared.open([url], withApplicationAt: Self.claudeApp, configuration: NSWorkspace.OpenConfiguration()) { _, _ in }
  }

  // MARK: Questions

  func ask(_ what: String, _ names: [String], preselected: String?) async -> String? {
    let choice = NSPopUpButton(frame: NSRect(x: 0, y: 0, width: 260, height: 26))
    choice.addItems(withTitles: names)
    if let preselected { choice.selectItem(withTitle: preselected) }
    let alert = NSAlert()
    alert.messageText = "Which Claude is this for?"
    alert.informativeText = "You opened \(what). Cancel drops it: you can click the link again."
    alert.accessoryView = choice
    alert.addButton(withTitle: "Open")
    alert.addButton(withTitle: "Cancel")
    alert.window.initialFirstResponder = choice
    return await run(alert) == .alertFirstButtonReturn ? choice.titleOfSelectedItem : nil
  }

  func alert(_ text: String) {
    let alert = NSAlert()
    alert.messageText = "SecundOh"
    alert.informativeText = text
    waiting += 1
    Task {
      _ = await run(alert, closesAfter: 60)
      waiting -= 1
    }
  }

  private func run(_ alert: NSAlert, closesAfter seconds: Double? = nil) async -> NSApplication.ModalResponse {
    // From the run loop, not from the main queue: that one would wait for the answer, and the borders with it
    await withCheckedContinuation { answer in
      RunLoop.main.perform(inModes: [.common]) {
        MainActor.assumeIsolated {
          let timer = seconds.map { s in
            let t = Timer(timeInterval: s, repeats: false) { _ in MainActor.assumeIsolated { NSApp.abortModal() } }
            RunLoop.main.add(t, forMode: .common)
            return t
          }
          NSApp.activate(ignoringOtherApps: true)
          alert.window.level = .floating
          answer.resume(returning: alert.runModal())
          timer?.invalidate()
        }
      }
    }
  }
}
