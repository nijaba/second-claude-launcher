import Foundation

/// What install.sh accepts, for quick help while typing: the script checks it again itself (docs/design.md, D61)
public enum Allowed {
  public static func name(_ text: String) -> Bool { isPlain(text, upTo: 30) }
  public static func badge(_ text: String) -> Bool { isPlain(text, upTo: 3) }

  private static func isPlain(_ text: String, upTo most: Int) -> Bool {
    !text.isEmpty && text.count <= most && text.utf8.allSatisfy { c in
      switch c {
      case UInt8(ascii: "a")...UInt8(ascii: "z"), UInt8(ascii: "A")...UInt8(ascii: "Z"), UInt8(ascii: "0")...UInt8(ascii: "9"): true
      default: false
      }
    }
  }
}

/// What the add form starts with, so that no two second Claudes look the same (D61)
extension Status {
  private static let colors = ["#009E94", "#7A3E9D", "#C2410C", "#1D4ED8", "#B91C1C", "#4D7C0F", "#BE185D", "#475569"]

  /// The first color that no other one has
  public var newColor: String {
    let used = Set(copies.map { $0.color.uppercased() })
    return Self.colors.first { !used.contains($0) } ?? Self.colors[copies.count % Self.colors.count]
  }

  /// The first letter of its name, or the first two, or a number
  public func newBadge(for name: String) -> String {
    let used = Set(copies.map { $0.badge.uppercased() })
    let fromName = Allowed.name(name) ? [1, 2].filter { $0 <= name.count }.map { name.prefix($0).uppercased() } : []
    return (fromName + (2...99).map { "C\($0)" }).first { !used.contains($0) } ?? "C2"
  }
}

/// A script's words, for the window: the scripts also speak to people in Terminal
public enum ForWindow {
  public static func words(_ text: String) -> String {
    var text = text
    if let start = text.range(of: " To delete it, run:\n") {
      let end = text[start.upperBound...].firstIndex(of: "\n") ?? text.endIndex
      text.removeSubrange(start.lowerBound..<end)
    }
    for (terminal, window) in [(" (see --help)", ""), ("or use --no-icon", "or turn off its badged icon"),
                               (": check with ./router.sh status", ", so look here again in a moment")] {
      text = text.replacingOccurrences(of: terminal, with: window)
    }
    return text
  }
}
