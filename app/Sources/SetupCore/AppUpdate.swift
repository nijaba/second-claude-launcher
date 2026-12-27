import Foundation
import Observation

/// SecundOh's own updates (docs/design.md, D62). GitHub is asked only when the user clicks, or once a day if they turned that on.
@MainActor @Observable public final class AppUpdate {
  /// The newest version, if it is newer than this one
  public var newVersion: String? {
    found.flatMap { Self.isVersion($0) && $0.compare(version, options: .numeric) == .orderedDescending ? $0 : nil }
  }
  public var isDaily: Bool { didSet { memory.set(isDaily, forKey: "checksDaily") } }
  public private(set) var isChecking = false
  public internal(set) var isInstalling = false
  /// What to tell the user, once
  public var message: String?

  public let version: String
  private var found: String? { didSet { memory.set(found, forKey: "newestVersion") } }
  private let runner: ScriptRunner
  private let memory: UserDefaults

  public init(runner: ScriptRunner, version: String, memory: UserDefaults = .standard) {
    self.runner = runner
    self.version = version
    self.memory = memory
    isDaily = memory.bool(forKey: "checksDaily")
    found = memory.string(forKey: "newestVersion")
  }

  /// The user asked: there is always an answer
  public func check() async {
    guard !isChecking, !isInstalling else { return }
    if let problem = await ask() { message = problem }
    else if newVersion == nil { message = "You have the newest version of SecundOh, \(version)." }
  }

  /// Once a day, if the user turned that on. Without a connection it tries again after an hour.
  public func checkIfDue(now: Date = Date()) async {
    guard isDaily, !isChecking, !isInstalling, now >= memory.object(forKey: "nextCheck") as? Date ?? .distantPast else { return }
    let failed = await ask() != nil
    memory.set(now + (failed ? 1 : 24) * 3600, forKey: "nextCheck")
  }

  /// Returns why it couldn't, or nil
  private func ask() async -> String? {
    isChecking = true
    defer { isChecking = false }
    do {
      let result = try await runner.run(ScriptCall("self-update.sh", ["check"]))
      guard result.code == 0 else { return ForWindow.words(result.errors) }
      let answer = result.output.trimmingCharacters(in: .whitespacesAndNewlines)
      found = Self.isVersion(answer) ? answer : nil
      return nil
    } catch { return error.localizedDescription }
  }

  /// What the swap left for the SecundOh that it opened: whether it worked
  func takeResult() -> Bool {
    defer { ["updatedTo", "updateProblem"].forEach(memory.removeObject) }
    if let problem = memory.string(forKey: "updateProblem") {
      message = problem
      return false
    }
    guard memory.string(forKey: "updatedTo") != nil else { return false }
    message = "SecundOh is updated to \(version)."
    return true
  }

  private static func isVersion(_ text: String) -> Bool { text.wholeMatch(of: /[0-9]+\.[0-9]+\.[0-9]+/) != nil }
}

extension SetupModel {
  /// Gets and builds the new version, then leaves its script waiting for this process to end. True if the app must quit now.
  public func updateItself(processID: Int32) async -> Bool {
    guard canChange, let new = update.newVersion else { return false }
    update.isInstalling = true
    defer { update.isInstalling = false }
    for call in [["get", new], ["start", String(processID)]] {
      // runOne does nothing if a change can't be made now: quitting then would leave no SecundOh running
      let problem = canChange ? await runOne(ScriptCall("self-update.sh", call)) : "SecundOh wasn't updated: it couldn't check your Claudes. Try again."
      if let problem {
        update.message = problem
        return false
      }
    }
    return true
  }

  /// In the SecundOh that an update opened: the second Claudes are updated too
  public func finishUpdate() async {
    guard canChange, update.takeResult() else { return }
    await perform(.update)
  }
}
