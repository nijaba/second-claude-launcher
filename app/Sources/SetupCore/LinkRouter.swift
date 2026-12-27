import Foundation

/// A running copy of Claude, as lib/copies.zsh gives it
public struct RunningClaude: Equatable, Sendable {
  public let pid: Int
  public let name: String
  /// Its data folder
  public let folder: String

  public init(pid: Int, name: String, folder: String) {
    self.pid = pid
    self.name = name
    self.folder = folder
  }

  public static func list(_ text: String) -> [RunningClaude] {
    text.split(separator: "\n").compactMap { line in
      let part = line.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
      guard part.count == 3, let pid = Int(part[0]), pid > 0, !part[1].isEmpty else { return nil }
      return RunningClaude(pid: pid, name: part[1], folder: part[2])
    }
  }
}

/// What the router asks of macOS and of the user. Only `send` and `openMain` are given the link (D26).
@MainActor public protocol LinkServices: AnyObject {
  func claudes() async throws -> [RunningClaude]
  /// The process ID of the Claude that was last the active app
  var lastUsed: Int? { get }
  /// ask, last, or the name of the copy that gets sign-in links (D31)
  var signIn: String { get }
  /// The one of these whose window is most in front
  func front(of pids: [Int]) -> Int?
  func has(_ session: String, _ claude: RunningClaude) -> Bool
  func mainHas(_ session: String) -> Bool
  /// The chosen name, or nil if canceled
  func ask(_ what: String, _ names: [String], preselected: String?) async -> String?
  func send(_ link: String, to pid: Int) throws
  func show(_ pid: Int) throws
  func openMain(_ link: String) throws
  func alert(_ text: String)
}

/// Which copy of Claude gets a claude:// link (docs/design.md, "Link router")
@MainActor public struct LinkRouter {
  private let services: any LinkServices

  public init(_ services: any LinkServices) { self.services = services }

  /// Claude takes claude:// when its main window loads. It is taken back from Claude, never from another app (D24).
  public nonisolated static func takesBack(from handler: String) -> Bool { handler == "com.anthropic.claudefordesktop" }

  private struct Gone: Error {}

  public func route(_ link: String) async {
    let signIn = Link.isSignIn(link)
    let session = signIn ? nil : Link.session(in: link)
    let what = signIn ? "a sign-in link" : session != nil ? "a link to a session" : "a link"

    guard let claudes = try? await services.claudes() else {
      return services.alert("Couldn't check which copies of Claude are running, so \(what) wasn't opened. Click it again.")
    }
    do {
      guard !claudes.isEmpty else { return try openWithoutAny(link, signIn: signIn, session: session) }
      let chosen: RunningClaude? = if signIn {
        await chooseForSignIn(claudes, what)
      } else if let session {
        await chooseForSession(claudes, session)
      } else {
        await choose(claudes, asks: false, what)
      }
      guard let chosen else { return }    // canceled
      // Still that copy? It may have quit while the question was open.
      guard try await services.claudes().contains(where: { $0.pid == chosen.pid && $0.name == chosen.name }) else { throw Gone() }
      try services.send(link, to: chosen.pid)
      // If this fails, no alert: the link has arrived (D29)
      try? services.show(chosen.pid)
    } catch {
      services.alert("Couldn't open \(what) in Claude. Click it again.")
    }
  }

  private func openWithoutAny(_ link: String, signIn: Bool, session: String?) throws {
    if signIn, !["ask", "last", "claude"].contains(services.signIn.lowercased()) {
      services.alert("Sign-in links go to \(services.signIn), which isn't running. Open it, then click the link again.")
    } else if let session, !services.mainHas(session) {
      services.alert("This link is for a session that your main Claude doesn't have, and no other copy is running. Open the copy that has it, then click the link again.")
    } else {
      try services.openMain(link)
    }
  }

  private func choose(_ claudes: [RunningClaude], asks: Bool, _ what: String) async -> RunningClaude? {
    if claudes.count == 1 { return claudes[0] }
    let recent = recent(claudes)
    if let recent, !asks { return recent }
    return await ask(claudes, recent, what)
  }

  private func chooseForSignIn(_ claudes: [RunningClaude], _ what: String) async -> RunningClaude? {
    let setting = services.signIn
    if ["ask", "last"].contains(setting.lowercased()) { return await choose(claudes, asks: setting.lowercased() == "ask", what) }
    if let named = claudes.first(where: { $0.name.lowercased() == setting.lowercased() }) { return named }
    return await ask(claudes, recent(claudes), "\(what). Those go to \(setting), which isn't running")
  }

  /// A session is in one copy only (D28): that one, or ask
  private func chooseForSession(_ claudes: [RunningClaude], _ session: String) async -> RunningClaude? {
    let having = claudes.filter { services.has(session, $0) }
    if !having.isEmpty { return await choose(having, asks: false, "a link to a session") }
    return await ask(claudes, recent(claudes), "a link to a session that no running copy has")
  }

  /// The copy used last, or else the one whose window is most in front
  private func recent(_ claudes: [RunningClaude]) -> RunningClaude? {
    if let last = claudes.first(where: { $0.pid == services.lastUsed }) { return last }
    let front = services.front(of: claudes.map(\.pid))
    return claudes.first { $0.pid == front }
  }

  private func ask(_ claudes: [RunningClaude], _ recent: RunningClaude?, _ what: String) async -> RunningClaude? {
    guard let name = await services.ask(what, claudes.map(\.name), preselected: recent?.name) else { return nil }
    return claudes.first { $0.name == name }
  }
}

enum Link {
  /// claude://login/..., and claude://claude.ai/ then magic-link, sso-callback or mcp-auth-callback
  static func isSignIn(_ link: String) -> Bool {
    // "claude:", the host, then the path
    let part = link.prefix { $0 != "?" && $0 != "#" }.lowercased().split(separator: "/")
    guard part.count > 1 else { return false }
    if part[1] == "login" { return true }
    return part[1] == "claude.ai" && part.count > 2 && ["magic-link", "sso-callback", "mcp-auth-callback"].contains(part[2])
  }

  /// The session it names, "local_" and an ID: a part of its path, or session= in its query (D28)
  static func session(in link: String) -> String? {
    let whole = link.prefix { $0 != "#" }.split(separator: "?", maxSplits: 1, omittingEmptySubsequences: false)
    var part = whole.first?.split(separator: "/").map(String.init) ?? []
    if whole.count > 1 {
      part += whole[1].split(separator: "&").filter { $0.hasPrefix("session=") }.map { String($0.dropFirst("session=".count)) }
    }
    // It becomes part of a file's path, so nothing else may pass
    return part.first { $0.range(of: "^local_[0-9a-fA-F]{8}(-[0-9a-fA-F]{4}){3}-[0-9a-fA-F]{12}$", options: .regularExpression) != nil }
  }
}

/// Does the Claude with this data folder have this session (D28)? It looks only at file names: Claude keeps each session in
/// a file named after it, two folders down in one of these. The file is never opened.
public enum SessionFiles {
  public static func folder(_ folder: String, has session: String) -> Bool {
    let disk = FileManager.default
    func names(_ path: String) -> [String] { (try? disk.contentsOfDirectory(atPath: path)) ?? [] }
    return ["claude-code-sessions", "local-agent-mode-sessions"].map { "\(folder)/\($0)" }.contains { top in
      names(top).contains { a in
        names("\(top)/\(a)").contains { disk.fileExists(atPath: "\(top)/\(a)/\($0)/\(session).json") }
      }
    }
  }
}
