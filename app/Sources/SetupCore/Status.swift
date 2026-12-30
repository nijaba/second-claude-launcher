import Foundation

/// The answer of status.sh --json (docs/design.md, D35).
public struct Status: Decodable, Equatable, Sendable {
  public struct Claude: Decodable, Equatable, Sendable {
    public let installed: Bool
    public let version, app, data: String
    /// The same for every copy, as they all run this app (D49)
    public var versionWords: String { version.isEmpty ? "unknown version" : "Claude \(version)" }
    public let running: Running
    /// nil if it couldn't be measured
    public internal(set) var dataBytes: Int?
    let reopen: Bool?
    /// It still runs the Claude from before an update (D54)
    public var mustReopen: Bool { reopen == true }
    let setup: Bool?
    /// It has instructions or skills that a new Claude can start with (D65)
    public var hasSetup: Bool { setup == true }
    public var sizeWords: String? { Status.sizeWords(dataBytes) }
  }

  public struct Copy: Decodable, Equatable, Sendable, Identifiable {
    public let name, app, data: String
    public let dataExists: Bool
    /// nil if it couldn't be measured
    public internal(set) var dataBytes: Int?
    let reopen: Bool?
    /// It still runs the Claude from before an update (D54)
    public var mustReopen: Bool { reopen == true }
    public let badge, color: String
    public let icon, command: Bool
    private let baseName: BaseName?
    /// What its badge is on (D55). Its picture is the copy that the app keeps.
    public var base: BaseIcon {
      switch baseName ?? .claude {
      case .claude: .claude
      case .orange: .orange
      case .picture: .picture(app + "/Contents/Resources/Base.png")
      }
    }
    public let version: String
    public let update: Update
    public let running: Running
    /// Whether it ever was (D53)
    public let signedIn: SignedIn?
    public var id: String { app }

    private enum BaseName: String, Decodable { case claude, orange, picture }
    private enum CodingKeys: String, CodingKey {
      case name, app, data, dataExists, dataBytes, reopen, badge, color, icon, command, version, update, running, signedIn
      case baseName = "base"
    }

    /// Not when a newer SecundOh made it: installing again would put an older version over it
    public var canEdit: Bool { update != .newer }

    public var sizeWords: String? { Status.sizeWords(dataBytes) }

    public var stateWords: String { running.words }

    /// nil if there is nothing to say
    public var updateWords: String? {
      switch update {
      case .none: nil
      case .available: "Needs an update"
      case .newer: "Made by a newer SecundOh"
      }
    }
  }

  public struct Router: Decodable, Equatable, Sendable {
    public let installed, running: Bool
    public let links: Links
    public let linksApp, signIn, version, update: String
    public let signInChoices: [String]
    /// The links are never taken from another app (D24)
    public var canTurnOn: Bool { links != .other && links != .unknown }
    /// Still the separate app of earlier versions (D60)
    public var isEarlierApp: Bool { installed && update == "available" }
    /// Who can get sign-in links. The one that is set stays shown, even if that copy isn't there any more.
    public var signInOptions: [String] {
      let known = ["ask", "last"] + signInChoices
      return known.contains(signIn) || signIn.isEmpty ? known : known + [signIn]
    }
  }

  /// The colored borders (D59)
  public struct Borders: Decodable, Equatable, Sendable {
    public let on, running, windOh: Bool
  }

  /// An update of Claude itself (D64)
  public struct ClaudeUpdate: Decodable, Equatable, Sendable {
    /// Empty if none waits
    public let version: String
    /// Whether Claude's installer runs: it waits until every Claude has quit
    public let installing: Running
  }

  public enum Running: String, Decodable, Sendable {
    case yes, no, unknown

    public var words: String {
      switch self {
      case .yes: "Running"
      case .no: "Not running"
      case .unknown: "Couldn't check whether it runs"
      }
    }
  }

  public enum SignedIn: String, Decodable, Sendable { case yes, no, unknown }
  public enum Update: String, Decodable, Sendable { case available, none, newer }
  public enum Links: String, Decodable, Sendable { case router, claude, none, other, unknown }

  public let format: Int
  public let version: String
  public private(set) var claude: Claude
  public private(set) var copies: [Copy]
  public let router: Router
  /// nil if the scripts say nothing of them
  public let borders: Borders?
  /// nil if the scripts say nothing of it
  public let claudeUpdate: ClaudeUpdate?
  let reminder: Bool?
  /// The notifications are on (D57)
  public var notifies: Bool { reminder == true }
  let shortcuts: Bool?
  /// The shortcuts to go to each Claude are on (D63)
  public var hasShortcuts: Bool { shortcuts == true }

  /// What is on in the background, for the main window (D69)
  public var backgroundWords: String {
    let on = [("borders", borders?.on == true), ("links", router.installed), ("shortcuts", hasShortcuts), ("notifications", notifies)].filter(\.1).map(\.0)
    return on.isEmpty ? "Nothing is on in the background" : "In the background: \(on.joined(separator: ", "))"
  }

  /// What needs the user in the settings, or nil
  public var backgroundProblem: String? {
    let stopped = [("borders", borders.map { $0.on && !$0.running } ?? false), ("links", router.installed && !router.running)].filter(\.1).map(\.0)
    if !stopped.isEmpty { return "Not running: \(stopped.joined(separator: ", "))" }
    guard router.installed else { return nil }
    if router.links == .other { return "Another app has Claude's links" }
    return router.isEarlierApp ? "Claude Link Router can move into SecundOh" : nil
  }

  /// The names of those that an update would change
  public var toUpdate: [String] { copies.filter { $0.update == .available }.map { "Claude \($0.name)" } }

  /// Whether a listed copy has that name, whatever its case: macOS and the scripts ignore it
  public func isTaken(_ name: String) -> Bool { copies.contains { $0.name.lowercased() == name.lowercased() } }

  /// This state, with the disk space as it was measured before
  func withSizes(of old: Status?) -> Status {
    var new = self
    new.claude.dataBytes = old?.claude.dataBytes
    for i in new.copies.indices {
      new.copies[i].dataBytes = old?.copies.first { $0.data == new.copies[i].data }?.dataBytes
    }
    return new
  }

  static func sizeWords(_ bytes: Int?) -> String? {
    bytes.map { ByteCountFormatter.string(fromByteCount: Int64($0), countStyle: .file) }
  }

  public struct UnknownFormat: Error {}

  public init(json: Data) throws {
    self = try JSONDecoder().decode(Status.self, from: json)
    guard format == 1 else { throw UnknownFormat() }
  }
}
