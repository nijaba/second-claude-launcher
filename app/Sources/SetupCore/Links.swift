import Foundation

/// The only web addresses the app opens. They say nothing of the user or the copies (docs/design.md, D46, D50 and D52).
public enum Links {
  public static let usage = URL(string: "https://claude.ai/settings/usage")!
  public static let repository = URL(string: "https://github.com/nijaba/secundoh")!
  public static let releases = URL(string: "https://github.com/nijaba/secundoh/releases/latest")!
  public static let privacy = URL(string: "https://nijalabs.com/privacy/secundoh")!

  /// The scripts' version, which is also the app's (B3)
  public static func nameAndVersion(_ status: Status?) -> String {
    ["SecundOh", status?.version ?? ""].filter { !$0.isEmpty }.joined(separator: " ")
  }
}
