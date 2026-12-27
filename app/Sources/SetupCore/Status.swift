import Foundation

/// The answer of status.sh --json (docs/design.md, D35).
public struct Status: Decodable, Equatable, Sendable {
  public struct Claude: Decodable, Equatable, Sendable {
    public let installed: Bool
    public let version: String
  }

  public struct Copy: Decodable, Equatable, Sendable, Identifiable {
    public let name, app, data: String
    public let dataExists: Bool
    public let badge, color: String
    public let icon, command: Bool
    public let version: String
    public let update: Update
    public let running: Running
    public var id: String { app }

    public var stateWords: String {
      switch running {
      case .yes: "Running"
      case .no: "Not running"
      case .unknown: "Couldn't check whether it runs"
      }
    }
  }

  public struct Router: Decodable, Equatable, Sendable {
    public let installed, running: Bool
    public let links: Links
    public let linksApp, signIn, version, update: String
    public let signInChoices: [String]
  }

  public enum Running: String, Decodable, Sendable { case yes, no, unknown }
  public enum Update: String, Decodable, Sendable { case available, none, newer }
  public enum Links: String, Decodable, Sendable { case router, claude, none, other, unknown }

  public let format: Int
  public let version: String
  public let claude: Claude
  public let copies: [Copy]
  public let router: Router

  public struct UnknownFormat: Error {}

  public init(json: Data) throws {
    self = try JSONDecoder().decode(Status.self, from: json)
    guard format == 1 else { throw UnknownFormat() }
  }
}
