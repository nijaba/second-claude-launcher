/// The shortcuts to go to each Claude (docs/design.md, D63): Control+Option+Command and a digit, in the order of the window's
/// list. 1 is the main Claude.
public enum Shortcuts {
  public enum Act: Equatable, Sendable {
    /// Brings the one with that process ID forward
    case show(Int)
    case openMain
    /// Opens a second Claude, from its app
    case open(String)
  }

  public static func count(_ status: Status) -> Int { status.claude.installed ? min(status.copies.count + 1, 9) : 0 }

  public static func words(for number: Int) -> String { "⌃⌥⌘\(number)" }

  public static func name(of number: Int, in status: Status) -> String {
    number == 1 ? "Claude" : "Claude \(status.copies[number - 2].name)"
  }

  /// nil for a number that no Claude has
  public static func act(_ number: Int, in status: Status, running: [RunningClaude]) -> Act? {
    guard number >= 1, number <= count(status) else { return nil }
    let copy = number == 1 ? nil : status.copies[number - 2]
    let folder = copy.map { $0.data + "/desktop" } ?? status.claude.data
    if let one = running.first(where: { $0.folder == folder }) { return .show(one.pid) }
    return copy.map { .open($0.app) } ?? .openMain
  }
}
