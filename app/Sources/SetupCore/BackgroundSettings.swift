import Foundation

/// What SecundOh does while its window is closed (docs/design.md, D60). The login item is the only place where this is kept:
/// lib/background.zsh writes it, and the app only reads it.
public struct BackgroundSettings: Equatable, Sendable {
  public static let flag = "--background"
  public static func loginItem(home: String) -> String {
    home + "/Library/LaunchAgents/local.second-claude-launcher.secundoh-background.plist"
  }

  public private(set) var borders = false, links = false, notifications = false, shortcuts = false
  /// ask, last, or the name of the copy that gets sign-in links (D31)
  public private(set) var signIn = "ask"
  public var anything: Bool { borders || links || notifications || shortcuts }

  /// With no login item, or one that isn't ours, nothing is on
  public init(loginItem data: Data?) {
    guard let data, let item = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any],
          let arguments = item["ProgramArguments"] as? [String], arguments.count > 1, arguments[1] == Self.flag else { return }
    let on = arguments.dropFirst(2)
    borders = on.contains("borders")
    links = on.contains("links")
    notifications = on.contains("reminder")
    shortcuts = on.contains("shortcuts")
    if let setting = on.first(where: { $0.hasPrefix("sign-in=") }) { signIn = String(setting.dropFirst("sign-in=".count)) }
  }
}
