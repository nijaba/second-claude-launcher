import Foundation

/// Something the user has to do, for a notification (docs/design.md, D57)
public struct Notice: Equatable, Sendable {
  public enum Kind: String, CaseIterable, Sendable { case reopen, update, links, release, claude, closed, limit }
  public let kind: Kind
  public let title, body: String
  /// The same for the same thing to do
  public let id: String
  /// Whose it is, for a kind that several Claudes can have at once
  var subject = ""
  /// For macOS: a later one with the same replaces it
  public var identifier: String { Self.name(kind, subject) }

  /// `appName`: the name of the app with that bundle ID
  public static func all(_ status: Status, newVersion: String? = nil, appName: (String) -> String = { $0 }) -> [Notice] {
    var found: [Notice] = []
    var old = status.copies.filter(\.mustReopen).map { "Claude \($0.name)" }
    if status.claude.mustReopen { old.insert("Claude", at: 0) }
    if !old.isEmpty {
      found.append(Notice(kind: .reopen, title: "Claude was updated", body: "Quit and reopen \(words(old)) to use the new version.",
                          id: "\(status.claude.version) \(old.joined(separator: ", "))"))
    }
    let behind = status.toUpdate
    if !behind.isEmpty {
      found.append(Notice(kind: .update, title: "SecundOh was updated", body: "Open SecundOh and click Update to update \(words(behind)) too.",
                          id: "\(status.version) \(behind.joined(separator: ", "))"))
    }
    if status.router.installed, status.router.links == .other {
      found.append(Notice(kind: .links, title: "Claude links go to another app",
                          body: "\(appName(status.router.linksApp)) has them now. To get them back, quit and reopen Claude.",
                          id: status.router.linksApp))
    }
    if let newVersion {
      found.append(Notice(kind: .release, title: "SecundOh \(newVersion) is available", body: "Open SecundOh and click Update SecundOh.", id: newVersion))
    }
    return found
  }

  private static func words(_ names: [String]) -> String {
    names.formatted(.list(type: .and).locale(Locale(identifier: "en_US")))
  }

  private static func name(_ kind: Kind, _ subject: String) -> String { subject.isEmpty ? kind.rawValue : "\(kind.rawValue).\(subject)" }
  private static func key(_ kind: Kind, _ subject: String = "") -> String { "notice.\(name(kind, subject))" }

  /// The ID of the last one given for it
  static func given(_ kind: Kind, _ subject: String, memory: UserDefaults) -> String? { memory.string(forKey: key(kind, subject)) }

  /// Those not given yet. A kind that isn't there any more is forgotten, so that it can come again: but for a Claude update, which
  /// is given once for each version, also after SecundOh has started again.
  public static func new(_ all: [Notice], memory: UserDefaults = .standard) -> [Notice] {
    for kind in Kind.allCases where kind != .claude && !all.contains(where: { $0.kind == kind }) { memory.removeObject(forKey: key(kind)) }
    return all.filter { memory.string(forKey: key($0.kind, $0.subject)) != $0.id }
  }

  public func remember(memory: UserDefaults = .standard) { memory.set(id, forKey: Self.key(kind, subject)) }
}
