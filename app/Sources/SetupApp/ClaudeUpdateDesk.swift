import AppKit
import SetupCore

/// Looks for updates of Claude itself (docs/design.md, D64), rarely unless there is something to follow
@MainActor final class ClaudeUpdateDesk {
  private let model: SetupModel
  private let changed: () -> Void
  private var files: [FileStamp?]?
  private var lastLook = Date.distantPast
  private var isLooking = false
  private var notices: [Notice] = []

  private static let watched = [User.home + "/Library/Caches/com.anthropic.claudefordesktop.ShipIt/ShipItState.plist",
                                "/Applications/Claude.app/Contents/Info.plist"]

  /// `changed` is called when there is something else to notify
  init(model: SetupModel, changed: @escaping () -> Void) {
    self.model = model
    self.changed = changed
  }

  /// Every 2 seconds, while the window is open or the notifications are on
  func tick() {
    let update = model.claudeUpdate
    if update.notices != notices {
      notices = update.notices
      changed()
    }
    let now = Self.watched.map { FileStamp($0) }
    let follows = update.waiting != nil || !update.closed.isEmpty
    guard !isLooking, update.phase != .idle || now != files || follows && Date().timeIntervalSince(lastLook) >= 20 else { return }
    isLooking = true
    Task {
      // Not if a change is being made: then at the next tick
      if await model.watch() { (files, lastLook) = (now, Date()) }
      isLooking = false
    }
  }

  /// Opens one, or brings it forward if it runs. Returns why it couldn't, or nil.
  static func open(_ one: ClaudeUpdate.Member, runner: ScriptRunner) async -> String? {
    do {
      if let app = one.app {
        _ = try await NSWorkspace.shared.openApplication(at: URL(filePath: app), configuration: .init())
        return nil
      }
      let result = try await runner.run(ScriptCall("open-main.sh"))
      return result.code == 0 ? nil : ForWindow.words(result.errors)
    } catch { return error.localizedDescription }
  }
}
