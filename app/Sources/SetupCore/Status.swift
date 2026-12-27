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
    public let dataBytes: Int?
    public var sizeWords: String? { Status.sizeWords(dataBytes) }
  }

  public struct Copy: Decodable, Equatable, Sendable, Identifiable {
    public let name, app, data: String
    public let dataExists: Bool
    /// nil if it couldn't be measured
    public let dataBytes: Int?
    public let badge, color: String
    public let icon, command: Bool
    public let version: String
    public let update: Update
    public let running: Running
    public var id: String { app }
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

  public enum Update: String, Decodable, Sendable { case available, none, newer }
  public enum Links: String, Decodable, Sendable { case router, claude, none, other, unknown }

  public let format: Int
  public let version: String
  public let claude: Claude
  public let copies: [Copy]
  public let router: Router

  /// Whether a listed copy has that name, whatever its case: macOS and the scripts ignore it
  public func isTaken(_ name: String) -> Bool { copies.contains { $0.name.lowercased() == name.lowercased() } }

  static func sizeWords(_ bytes: Int?) -> String? {
    bytes.map { ByteCountFormatter.string(fromByteCount: Int64($0), countStyle: .file) }
  }

  public struct UnknownFormat: Error {}

  public init(json: Data) throws {
    self = try JSONDecoder().decode(Status.self, from: json)
    guard format == 1 else { throw UnknownFormat() }
  }
}
