import Foundation
import Observation

/// What the window shows. The state always comes from status.sh, never from what a change should have done.
@MainActor @Observable public final class SetupModel {
  /// nil until it is read, and whenever it can't be: then no change is offered
  public private(set) var status: Status?
  public private(set) var statusProblem: String?
  public private(set) var busy = false
  public private(set) var report: Report?
  public let guide: SignInGuide
  public let update: AppUpdate
  public let claudeUpdate: ClaudeUpdate
  public let usage: UsageHistory

  private let runner: ScriptRunner
  private var waiting: [CheckedContinuation<Void, Never>] = []
  private var reads = 0
  private var reading = 0

  public init(runner: ScriptRunner, guide: SignInGuide? = nil, update: AppUpdate? = nil, claudeUpdate: ClaudeUpdate? = nil,
              usage: UsageHistory? = nil) {
    self.runner = runner
    self.guide = guide ?? SignInGuide()
    self.update = update ?? AppUpdate(runner: runner, version: "")
    self.claudeUpdate = claudeUpdate ?? ClaudeUpdate { _ in nil }
    self.usage = usage ?? UsageHistory(runner: runner, file: nil)
  }

  public var canChange: Bool { status != nil && !busy }
  public var canAdd: Bool { canChange && status?.claude.installed == true }
  /// Whether the add form is, or should be, open: the window and the menu both open it
  public var wantsAdd = false
  /// The same for Claude Usage: the window and a notification open it
  public var wantsUsage = false
  public func isTaken(_ name: String) -> Bool { status?.isTaken(name) ?? false }

  /// Reads the state again. During a change it does nothing: the change ends with that.
  public func refresh() async {
    if !busy { await read() }
  }

  /// A quick look at what runs and is signed in, for the guide and Claude's updates. Measuring the disk space takes longer, so it
  /// stays as it was. False if it couldn't look.
  @discardableResult public func watch() async -> Bool {
    guard !busy, reading == 0 else { return false }
    let before = reads
    guard let result = try? await runner.run(ScriptCall("status.sh", ["--json"])), result.code == 0,
          let found = try? Status(json: Data(result.output.utf8)), before == reads, !busy else { return false }
    await show(found.withSizes(of: status))
    return true
  }

  private func show(_ found: Status) async {
    status = found
    guide.follow(found)
    await claudeUpdate.follow(found)
  }

  /// Runs one change, then reads the state again. False if it couldn't start.
  @discardableResult public func perform(_ action: Action) async -> Bool {
    guard canChange, let now = status, action.canStart(with: now) else { return false }
    let folder = now.copies.first { $0.name == action.name }?.data
    busy = true
    report = nil
    do {
      report = Report(action, try await runner.run(action.call), folder: folder)
    } catch {
      report = Report(action, couldNotRun: error)
    }
    await finish()
    // Data deleted with a Claude takes its usage history with it (D66)
    if let status { usage.record(status) }
    return true
  }

  /// Opens the main Claude, or brings it forward. Returns why it couldn't, or nil.
  public func openMain() async -> String? { await runOne(ScriptCall("open-main.sh")) }

  /// Turns the colored borders on or off (D59). Returns why it couldn't, or nil.
  public func setBorders(_ on: Bool) async -> String? { await runOne(ScriptCall("borders.sh", [on ? "on" : "off"])) }

  /// windOh marks second Claudes too, so turning the borders on would show two
  public var bordersNeedQuestion: Bool { status?.borders.map { !$0.on && $0.windOh } ?? false }

  /// Turns SecundOh's notifications on or off (D57). Returns why it couldn't, or nil.
  public func setNotifications(_ on: Bool) async -> String? { await runOne(ScriptCall("reminder.sh", [on ? "on" : "off"])) }

  /// Turns the shortcuts to go to each Claude on or off (D63). Returns why it couldn't, or nil.
  public func setShortcuts(_ on: Bool) async -> String? { await runOne(ScriptCall("shortcuts.sh", [on ? "on" : "off"])) }

  /// windOh has the same shortcuts, so both would answer
  public var shortcutsNeedQuestion: Bool { status.map { !$0.hasShortcuts && $0.borders?.windOh == true } ?? false }

  /// Turns the link router on or off (D22). On also moves the separate app of earlier versions into SecundOh.
  public func setLinks(_ on: Bool) async -> String? { await runOne(ScriptCall("router.sh", [on ? "install" : "uninstall"])) }

  /// ask, last, or the name of a copy (D31)
  public func setSignIn(_ choice: String) async -> String? { await runOne(ScriptCall("router.sh", ["sign-in", choice])) }

  /// One at a time, as a second click could otherwise start a second Claude before the first is seen running
  func runOne(_ call: ScriptCall) async -> String? {
    guard canChange else { return nil }
    busy = true
    var problem: String?
    do {
      let result = try await runner.run(call)
      if result.code != 0 { problem = result.errors.isEmpty ? "It ended with code \(result.code)." : ForWindow.words(result.errors) }
    } catch {
      problem = error.localizedDescription
    }
    await finish()
    return problem
  }

  /// Ends a change: the state is read again, then others can start
  private func finish() async {
    await read()
    busy = false
    waiting.forEach { $0.resume() }
    waiting = []
  }

  /// Returns once no change is running, so that quitting never stops one halfway
  public func whenIdle() async {
    if busy { await withCheckedContinuation { waiting.append($0) } }
  }

  public func dismissReport() { report = nil }

  private func read() async {
    reads += 1
    reading += 1
    defer { reading -= 1 }
    let mine = reads
    var found: Status?, problem: String?
    do {
      let result = try await runner.run(ScriptCall("status.sh", ["--json", "--sizes"]))
      if result.code == 0 {
        found = try? Status(json: Data(result.output.utf8))
        if found == nil { problem = "Its answer couldn't be read." }
      } else {
        problem = result.errors.isEmpty ? "It ended with code \(result.code)." : result.errors
      }
    } catch {
      problem = error.localizedDescription
    }
    // An answer that a later read has overtaken is old news
    guard mine == reads else { return }
    statusProblem = problem
    if let found { await show(found) } else { status = nil }
  }
}
