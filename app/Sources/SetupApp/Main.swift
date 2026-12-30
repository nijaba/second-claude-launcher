import AppKit
import BordersCore
import SetupCore
import SwiftUI

// One SecundOh runs at a time, with or without its window (docs/design.md, D60). The login item starts it with
// --background: hidden, and it goes on when its window is closed. Opened by the user with nothing on in the background, it
// is an ordinary app that ends with its window.

@main enum Start {
  @MainActor static func main() {
    let app = NSApplication.shared
    let delegate = AppDelegate(background: CommandLine.arguments.contains(BackgroundSettings.flag))
    app.delegate = delegate
    withExtendedLifetime(delegate) { app.run() }
  }
}

/// The user's home folder and name as macOS records them, not as the environment says
enum User {
  static let home = NSHomeDirectoryForUser(NSUserName()) ?? NSHomeDirectory()
  static let name = NSUserName()
}

@MainActor final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate, NSMenuItemValidation {
  /// The login item started this one
  private let background: Bool
  private let runner = ScriptRunner(
    scripts: (Bundle.main.resourceURL ?? Bundle.main.bundleURL).appending(path: "scripts"),
    environment: ScriptRunner.environment(home: User.home, user: User.name, temporaryFolder: NSTemporaryDirectory()))
  private lazy var model = SetupModel(runner: runner, update: AppUpdate(
    runner: runner, version: Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""),
    claudeUpdate: ClaudeUpdate { [runner] in await ClaudeUpdateDesk.open($0, runner: runner) },
    usage: UsageHistory(runner: runner, file: UsageHistory.file(home: User.home)))
  private lazy var links = LinkDesk(runner: runner)
  private lazy var notices = NoticeDesk(runner: runner, usage: model.usage, newVersion: { [weak self] in self?.model.update.newVersion },
                                        claudeUpdate: { [weak self] in self?.model.claudeUpdate.notices ?? [] }) { [weak self] in self?.noticeClicked($0) }
  private lazy var claudeUpdates = ClaudeUpdateDesk(model: model) { [weak self] in self?.notices.check() }
  private let borders = BordersDrawer()
  private lazy var shortcuts = ShortcutDesk(runner: runner, links: links)
  private var window: NSWindow?
  private var settingsWindow: NSWindow?
  private var settings = BackgroundSettings(loginItem: nil)
  private var loginItemSeen: FileStamp?
  private var openedByLink = false
  private var program: ProgramFile
  private var timers: [Timer] = []

  private static let id = "io.github.nijaba.secundoh"
  private static let show = Notification.Name("\(id).show"), showSettings = Notification.Name("\(id).settings"), started = Notification.Name("\(id).started")
  private static let programPath = Bundle.main.executablePath ?? CommandLine.arguments[0]
  private static let loginItem = BackgroundSettings.loginItem(home: User.home)

  init(background: Bool) {
    self.background = background
    program = ProgramFile(id: FileStamp(Self.programPath)?.number ?? 0)
  }

  // MARK: Starting

  func applicationWillFinishLaunching(_ notification: Notification) {
    NSApp.mainMenu = mainMenu()
    // As text: a link that isn't quite an address still reaches Claude as it was
    NSAppleEventManager.shared().setEventHandler(self, andSelector: #selector(openLink(_:reply:)),
                                                 forEventClass: AEEventClass(kInternetEventClass), andEventID: AEEventID(kAEGetURL))
  }

  func applicationDidFinishLaunching(_ notification: Notification) {
    let center = DistributedNotificationCenter.default()
    center.addObserver(self, selector: #selector(askedToShow), name: Self.show, object: nil, suspensionBehavior: .deliverImmediately)
    center.addObserver(self, selector: #selector(showSettings), name: Self.showSettings, object: nil, suspensionBehavior: .deliverImmediately)
    center.addObserver(self, selector: #selector(otherStarted), name: Self.started, object: nil, suspensionBehavior: .deliverImmediately)
    let another = NSRunningApplication.runningApplications(withBundleIdentifier: Self.id).contains { $0 != .current }
    if background {
      if another { tell(Self.started) }
      every(1) { $0.readSettings() }
      every(5) { $0.checkProgram() }
      readSettings()
      watchForUpdates()
    } else if another {
      // As with "open -n": the one that runs shows its window
      tell(Self.show)
      DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { exit(0) }
    } else {
      // The link that opened it, if one did, arrives about now
      DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
        guard !self.openedByLink else { return }
        self.showWindow()
        self.watchForUpdates()
      }
    }
  }

  /// Each does something once a day at most
  private func daily() {
    checkForUpdates()
    Task { await model.usage.recordIfDue() }
  }

  /// Asks GitHub only if the user turned that on, and once a day
  private func checkForUpdates() {
    Task {
      let before = model.update.newVersion
      await model.update.checkIfDue()
      if model.update.newVersion != before { notices.check() }
    }
  }

  private func updateItself() {
    Task {
      guard await model.updateItself(processID: getpid()) else { return }
      while links.busy { try? await Task.sleep(for: .milliseconds(300)) }
      exit(0)    // a normal end: launchd doesn't start the old one again
    }
  }

  private func every(_ seconds: Double, _ act: @escaping @MainActor (AppDelegate) -> Void) {
    let timer = Timer(timeInterval: seconds, repeats: true) { [weak self] _ in MainActor.assumeIsolated { if let self { act(self) } } }
    timer.tolerance = seconds / 5
    RunLoop.main.add(timer, forMode: .common)
    timers.append(timer)
  }

  private func watchForUpdates() {
    every(2) { if $0.window != nil || $0.settings.notifications { $0.claudeUpdates.tick() } }
    every(600) { $0.daily() }
    daily()
  }

  private func tell(_ name: Notification.Name) {
    DistributedNotificationCenter.default().postNotificationName(name, object: nil, userInfo: nil, deliverImmediately: true)
  }

  @objc private func askedToShow() { showWindow() }

  /// The login item has just started another one: that one stays. This one ends once it is free, and hands its window over.
  @objc private func otherStarted() {
    guard !background else { return }
    Task {
      await model.whenIdle()
      while window?.attachedSheet != nil || settingsWindow?.attachedSheet != nil || links.busy { try? await Task.sleep(for: .milliseconds(300)) }
      if window != nil { tell(settingsWindow?.isVisible == true ? Self.showSettings : Self.show) }
      try? await Task.sleep(for: .milliseconds(200))
      exit(0)
    }
  }

  // MARK: What is on

  private func readSettings() {
    let stamp = FileStamp(Self.loginItem)
    guard stamp != loginItemSeen || stamp == nil else { return }
    loginItemSeen = stamp
    settings = BackgroundSettings(loginItem: FileManager.default.contents(atPath: Self.loginItem))
    links.takenByAnother = { [weak self] in self?.notices.check() }
    settings.borders ? borders.start() : borders.stop()
    links.signIn = settings.signIn
    settings.notifications ? notices.start() : notices.stop()
    settings.links ? links.start() : links.stop()
    settings.shortcuts ? shortcuts.start() : shortcuts.stop()
    // Nothing left to do: a normal end, so launchd doesn't start it again
    if !settings.anything, window == nil, !links.busy, !model.busy { exit(0) }
  }

  /// After an update the new program must take over
  private func checkProgram() {
    let state = program.check(FileStamp(Self.programPath)?.number)
    guard state != .same, !model.busy, !links.busy, model.claudeUpdate.phase == .idle else { return }
    exit(state == .replaced ? 1 : 0)    // 1: launchd starts the new one
  }

  @objc private func openLink(_ event: NSAppleEventDescriptor, reply: NSAppleEventDescriptor) {
    guard let link = event.paramDescriptor(forKeyword: AEKeyword(keyDirectObject))?.stringValue else { return }
    openedByLink = true
    if !background { readSettingsOnce() }
    Task {
      await links.route(link)
      // The login item had stopped, so the link opened this one only for itself
      if !background, window == nil, !links.busy { exit(0) }
    }
  }

  private func readSettingsOnce() {
    settings = BackgroundSettings(loginItem: FileManager.default.contents(atPath: Self.loginItem))
    links.signIn = settings.signIn
    // A link that arrives while the router is off is still opened, then Claude gets its links back
    if !settings.links { links.giveBack() }
  }

  // MARK: The window

  private var staysHidden: Bool { background && settings.anything }

  func showWindow() {
    // Before the window: an app without a Dock icon has no menu bar either
    NSApp.setActivationPolicy(.regular)
    if window == nil {
      let isFine = Place.isFine(app: Bundle.main.bundlePath, home: User.home)
      let new = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 600, height: 700),
                         styleMask: [.titled, .closable, .miniaturizable, .resizable], backing: .buffered, defer: false)
      new.title = "SecundOh"
      new.isReleasedWhenClosed = false
      let content = NSHostingController(rootView: Group { if isFine { CopiesView(model: model, updateItself: { [weak self] in self?.updateItself() },
        showSettings: { [weak self] in self?.showSettings(nil) }) } else { MoveView() } })
      // Else the window would shrink to the least it needs
      content.sizingOptions = .minSize
      new.contentViewController = content
      if !new.setFrameUsingName("SecundOh") {
        // Not taller than the screen, less the title bar
        let height = min(700, (NSScreen.main?.visibleFrame.height ?? 728) - 28)
        new.setContentSize(isFine ? NSSize(width: 600, height: height) : NSSize(width: 460, height: 280))
        new.center()
      }
      new.setFrameAutosaveName("SecundOh")
      new.delegate = self
      window = new
    }
    window?.makeKeyAndOrderFront(nil)
    NSApp.activate(ignoringOtherApps: true)
  }

  /// The switches (D69). It goes with the main window.
  @objc private func showSettings(_ sender: Any?) {
    if window == nil { showWindow() }
    guard Place.isFine(app: Bundle.main.bundlePath, home: User.home) else { return }
    if settingsWindow == nil {
      let content = NSHostingController(rootView: SettingsView(model: model, checkNow: { [weak self] in self?.checkNow(nil) }))
      content.sizingOptions = .preferredContentSize
      let new = NSWindow(contentViewController: content)
      new.styleMask = [.titled, .closable]
      new.title = "SecundOh Settings"
      new.isReleasedWhenClosed = false
      if !new.setFrameUsingName("SecundOhSettings") { new.center() }
      new.setFrameAutosaveName("SecundOhSettings")
      settingsWindow = new
    }
    settingsWindow?.makeKeyAndOrderFront(nil)
    NSApp.activate(ignoringOtherApps: true)
  }

  func applicationShouldHandleReopen(_ app: NSApplication, hasVisibleWindows: Bool) -> Bool {
    showWindow()
    return false
  }

  func windowWillClose(_ notification: Notification) {
    settingsWindow?.close()
    settingsWindow = nil
    window?.contentViewController = nil
    window = nil
    if staysHidden {
      NSApp.setActivationPolicy(.accessory)
    } else {
      // After this event, as the window is still closing
      DispatchQueue.main.async { NSApp.terminate(nil) }
    }
  }

  func applicationShouldTerminate(_ app: NSApplication) -> NSApplication.TerminateReply {
    // Quit closes the window, and what is on goes on. Not at a logout or restart, which give a reason.
    let event = NSAppleEventManager.shared().currentAppleEvent
    if staysHidden, event?.attributeDescriptor(forKeyword: AEKeyword(kAEQuitReason)) == nil {
      if window?.attachedSheet == nil, settingsWindow?.attachedSheet == nil { window?.close() }
      return .terminateCancel
    }
    // A change is never stopped halfway
    guard model.busy else { return .terminateNow }
    Task {
      await model.whenIdle()
      app.reply(toApplicationShouldTerminate: true)
    }
    return .terminateLater
  }

  private func noticeClicked(_ kind: Notice.Kind?) {
    showWindow()
    // Not over another sheet, such as a form being filled in
    if kind == .limit, window?.attachedSheet == nil { model.wantsUsage = true }
  }

  @objc private func addSecondClaude(_ sender: Any?) {
    showWindow()
    model.wantsAdd = true
  }

  @objc private func checkNow(_ sender: Any?) {
    showWindow()
    Task { await model.update.check() }
  }

  @objc private func showHelp(_ sender: Any?) { NSWorkspace.shared.open(Links.repository) }
  @objc private func showPrivacy(_ sender: Any?) { NSWorkspace.shared.open(Links.privacy) }

  func validateMenuItem(_ item: NSMenuItem) -> Bool {
    item.action != #selector(addSecondClaude) || (model.canAdd && window?.attachedSheet == nil)
  }

  private func mainMenu() -> NSMenu {
    let bar = NSMenu()
    func add(_ title: String, _ items: [NSMenuItem]) -> NSMenu {
      let menu = NSMenu(title: title), item = NSMenuItem()
      menu.items = items
      item.submenu = menu
      bar.addItem(item)
      return menu
    }
    func item(_ title: String, _ action: String, _ key: String, _ modifiers: NSEvent.ModifierFlags = .command) -> NSMenuItem {
      let item = NSMenuItem(title: title, action: Selector((action)), keyEquivalent: key)
      item.keyEquivalentModifierMask = modifiers
      return item
    }
    _ = add("SecundOh", [
      item("About SecundOh", "orderFrontStandardAboutPanel:", ""), item("Check for Updates…", "checkNow:", ""), .separator(),
      item("Settings…", "showSettings:", ","), .separator(),
      item("Hide SecundOh", "hide:", "h"), item("Hide Others", "hideOtherApplications:", "h", [.command, .option]),
      item("Show All", "unhideAllApplications:", ""), .separator(), item("Quit SecundOh", "terminate:", "q"),
    ])
    _ = add("File", [item("Add a Second Claude…", "addSecondClaude:", "n"), .separator(), item("Close", "performClose:", "w")])
    _ = add("Edit", [
      item("Undo", "undo:", "z"), item("Redo", "redo:", "z", [.command, .shift]), .separator(),
      item("Cut", "cut:", "x"), item("Copy", "copy:", "c"), item("Paste", "paste:", "v"), item("Select All", "selectAll:", "a"),
    ])
    NSApp.windowsMenu = add("Window", [item("Minimize", "performMiniaturize:", "m"), item("Zoom", "performZoom:", "")])
    NSApp.helpMenu = add("Help", [item("SecundOh Help", "showHelp:", "?"), item("Privacy Policy", "showPrivacy:", "")])
    return bar
  }
}

/// Which file is at a path, and when it was changed
struct FileStamp: Equatable {
  let number: UInt64
  let changed: Date

  init?(_ path: String) {
    guard let a = try? FileManager.default.attributesOfItem(atPath: path), let number = a[.systemFileNumber] as? UInt64,
          let changed = a[.modificationDate] as? Date else { return nil }
    self.number = number
    self.changed = changed
  }
}
