import Foundation
import Observation

/// What the window shows. The state always comes from status.sh, never from what a change should have done.
@MainActor @Observable public final class SetupModel {
  /// nil until it is read, and whenever it can't be: then no change is offered
  public private(set) var status: Status?
  public private(set) var statusProblem: String?
  public private(set) var busy = false
  public private(set) var report: Report?

  private let runner: ScriptRunner
  private var waiting: [CheckedContinuation<Void, Never>] = []
  private var reads = 0

  public init(runner: ScriptRunner) { self.runner = runner }

  public var canChange: Bool { status != nil && !busy }
  public func isTaken(_ name: String) -> Bool { status?.isTaken(name) ?? false }

  /// Reads the state again. During a change it does nothing: the change ends with that.
  public func refresh() async {
    if !busy { await read() }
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
    return true
  }

  /// Opens the main Claude, or brings it forward. Returns why it couldn't, or nil. One at a time, as a second click could
  /// otherwise start a second one before the first is seen running.
  public func openMain() async -> String? {
    guard canChange else { return nil }
    busy = true
    var problem: String?
    do {
      let result = try await runner.run(ScriptCall("open-main.sh"))
      if result.code != 0 { problem = result.errors.isEmpty ? "It ended with code \(result.code)." : result.errors }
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
    status = found
    statusProblem = problem
  }
}
