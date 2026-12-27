import Foundation

/// What the notification after a Claude update says (docs/design.md, D57).
public struct Reminder: Equatable, Sendable {
  public let title = "Claude was updated"
  public let body: String
  /// The same for the same update and the same Claudes
  public let id: String

  /// nil if no Claude has to be reopened
  public init?(_ status: Status) {
    var names = status.copies.filter(\.mustReopen).map { "Claude \($0.name)" }
    if status.claude.mustReopen { names.insert("Claude", at: 0) }
    guard !names.isEmpty else { return nil }
    body = "Quit and reopen \(names.formatted(.list(type: .and).locale(Locale(identifier: "en_US")))) to use the new version."
    id = "\(status.claude.version) \(names.joined(separator: ", "))"
  }

  private static let key = "lastReminder"
  public static func isNew(_ id: String, memory: UserDefaults = .standard) -> Bool { memory.string(forKey: key) != id }
  public static func remember(_ id: String, memory: UserDefaults = .standard) { memory.set(id, forKey: key) }
}
