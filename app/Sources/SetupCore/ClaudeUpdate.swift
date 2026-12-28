import Foundation
import Observation

/// Claude's own updates while several Claudes are open (docs/design.md, D64). It only follows what status.sh says: it never
/// quits a Claude, and opens one only after the user's click.
@MainActor @Observable public final class ClaudeUpdate {
  public struct Member: Equatable, Sendable, Identifiable {
    /// Its data folder
    public let id: String
    public let name: String
    /// nil for the main Claude
    public let app: String?
    public internal(set) var isOpen: Bool
    public var words: String { app == nil ? name : "Claude \(name)" }
  }

  public enum Phase: Sendable {
    case idle
    /// Until the user has quit those that are open
    case quitting
    /// Until Claude's installer has ended
    case installing
    case opening
  }

  public private(set) var phase = Phase.idle
  /// The version of the update that waits. nil without a second Claude: then Claude does it all by itself.
  public private(set) var waiting: String?
  /// Those to open again, once the user clicked Update Claude
  public private(set) var noted: [Member] = []
  /// Second Claudes that closed while an update waited, until the user says what to do
  public private(set) var closed: [Member] = []
  /// What to tell the user, once
  public var message: String?

  public static let quitLimit: TimeInterval = 30 * 60, installLimit: TimeInterval = 2 * 60
  /// Claude alone usually updates itself before this
  static let noticeDelay: TimeInterval = 15 * 60
  /// For the installer to start
  private static let startLimit: TimeInterval = 10

  private let open: @MainActor (Member) async -> String?
  private var all: [Member] = []
  private var target = ""
  private var since = Date.distantPast
  private var firstSeen: Date?
  private var isLongWait = false

  /// `open` opens one, or brings it forward if it runs, and returns why it couldn't, or nil
  public init(open: @escaping @MainActor (Member) async -> String?) { self.open = open }

  // MARK: What the user clicks

  public func begin(now: Date = Date()) {
    guard phase == .idle, let waiting else { return }
    noted = all.filter { one in one.isOpen || closed.contains { $0.id == one.id } }
    closed = []
    target = waiting
    since = now
    phase = .quitting
  }

  public func cancel() {
    if phase == .quitting || phase == .installing { stop() }
  }

  public func reopenClosed() async {
    let these = closed
    closed = []
    let problems = await openAll(these)
    if !problems.isEmpty { message = problems.joined(separator: " ") }
  }

  public func leaveClosed() { closed = [] }

  // MARK: What status.sh says

  public func follow(_ status: Status, now: Date = Date()) async {
    let before = all, waitedBefore = waiting != nil
    let main = Member(id: status.claude.data, name: "Claude", app: nil, isOpen: status.claude.running == .yes)
    all = [main] + status.copies.map { Member(id: $0.data, name: $0.name, app: $0.app, isOpen: $0.running == .yes) }
    // ps failed: nothing is known of who is open, so nothing changes (D13)
    guard status.claude.running != .unknown, !status.copies.contains(where: { $0.running == .unknown }) else {
      all = before
      return
    }
    let version = status.copies.isEmpty ? "" : status.claudeUpdate?.version ?? ""
    if version != waiting ?? "" { firstSeen = now }
    waiting = version.isEmpty ? nil : version
    isLongWait = waiting != nil && now.timeIntervalSince(firstSeen ?? now) >= Self.noticeDelay

    switch phase {
    case .idle: findClosed(before, waited: waitedBefore || waiting != nil)
    case .quitting, .installing: await goOn(status, now: now)
    case .opening: break
    }
  }

  private func findClosed(_ before: [Member], waited: Bool) {
    // Opened again, or removed
    closed.removeAll { one in !all.contains { $0.id == one.id && !$0.isOpen } }
    guard waited else { return }
    closed += all.filter { one in
      one.app != nil && !one.isOpen && before.contains { $0.id == one.id && $0.isOpen } && !closed.contains { $0.id == one.id }
    }
  }

  private func goOn(_ status: Status, now: Date) async {
    for one in all {
      if let i = noted.firstIndex(where: { $0.id == one.id }) { noted[i].isOpen = one.isOpen } else if one.isOpen { noted.append(one) }
    }
    noted.removeAll { one in !all.contains { $0.id == one.id } }
    let installing = status.claudeUpdate?.installing ?? .unknown
    let isUpdated = status.claude.version.compare(target, options: .numeric) != .orderedAscending
    // Also when the installer has opened the main one by itself
    if isUpdated, installing == .no { return await finish("Claude was updated to \(status.claude.version).") }

    let open = noted.filter(\.isOpen).map(\.words)
    if !open.isEmpty {
      if phase == .installing { (phase, since) = (.quitting, now) }
      if now.timeIntervalSince(since) >= Self.quitLimit {
        stop("Claude wasn't updated: \(open.formatted(.list(type: .and).locale(Locale(identifier: "en_US")))) stayed open. "
          + "To try again, click Update Claude.")
      }
      return
    }
    if phase == .quitting { (phase, since) = (.installing, now) }
    let waited = now.timeIntervalSince(since)
    if installing == .no, waited >= Self.startLimit {
      await finish("Claude wasn't updated: its installer ended without doing it. Claude will try again by itself.")
    } else if waited >= Self.installLimit {
      stop("Claude's installer hasn't finished, so SecundOh opened nothing. Another Claude, which isn't in the list, may still be open. "
        + "You can open your Claudes from the list.")
    }
  }

  private func stop(_ words: String? = nil) {
    phase = .idle
    noted = []
    if let words { message = words }
  }

  private func finish(_ words: String) async {
    phase = .opening
    let problems = await openAll(noted.filter { !$0.isOpen })
    stop(([words] + problems).joined(separator: " "))
  }

  /// One after the other. Returns what to say of those that couldn't be opened.
  private func openAll(_ these: [Member]) async -> [String] {
    var problems: [String] = []
    for one in these {
      if let why = await open(one) { problems.append("\(one.words) couldn't be opened: \(why)") }
    }
    return problems
  }

  // MARK: Notifications (D57)

  public var notices: [Notice] {
    var found: [Notice] = []
    if !closed.isEmpty {
      let names = closed.map(\.words).formatted(.list(type: .and).locale(Locale(identifier: "en_US")))
      found.append(waiting != nil
        ? Notice(kind: .closed, title: "\(names) closed", body: "A Claude update was waiting. Open SecundOh to update Claude or to reopen it.",
                 id: "waiting \(names)")
        : Notice(kind: .closed, title: "Claude was updated", body: "\(names) had closed before. Open SecundOh to reopen it.", id: "updated \(names)"))
    }
    if let waiting, isLongWait {
      found.append(Notice(kind: .claude, title: "Claude \(waiting) is ready to install",
                          body: "It can't be installed while any Claude is open. Open SecundOh and click Update Claude.", id: waiting))
    }
    return found
  }
}
