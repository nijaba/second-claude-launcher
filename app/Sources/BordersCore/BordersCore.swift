import CoreGraphics
import Foundation

/// A running second Claude to mark, as lib/marks.zsh gives it
public struct Mark: Equatable, Sendable {
  public let pid: Int
  public let name: String
  /// 0xRRGGBB
  public let color: UInt32

  public init(pid: Int, name: String, color: UInt32) {
    self.pid = pid
    self.name = name
    self.color = color
  }

  public static func list(_ text: String) -> [Mark] {
    text.split(separator: "\n").compactMap { line in
      let part = line.split(separator: "\t", omittingEmptySubsequences: false)
      guard part.count == 3, let pid = Int(part[0]), pid > 0, !part[1].isEmpty, part[2].count == 7, part[2].hasPrefix("#"),
            let color = UInt32(part[2].dropFirst(), radix: 16) else { return nil }
      return Mark(pid: pid, name: String(part[1]), color: color)
    }
  }
}

/// A window on the screen. macOS also gives titles to programs allowed to record the screen: they are never read.
public struct OnScreen: Equatable, Sendable {
  public let id, pid, layer: Int
  public let alpha: Double
  /// From the top left of the main display
  public let bounds: CGRect

  public init(id: Int, pid: Int, layer: Int, alpha: Double, bounds: CGRect) {
    self.id = id
    self.pid = pid
    self.layer = layer
    self.alpha = alpha
    self.bounds = bounds
  }

  public init?(_ d: [String: Any]) {
    guard let id = d[kCGWindowNumber as String] as? Int, let pid = d[kCGWindowOwnerPID as String] as? Int,
          let b = d[kCGWindowBounds as String] as? NSDictionary, let bounds = CGRect(dictionaryRepresentation: b) else { return nil }
    self.init(id: id, pid: pid, layer: d[kCGWindowLayer as String] as? Int ?? 0,
              alpha: d[kCGWindowAlpha as String] as? Double ?? 1, bounds: bounds)
  }
}

/// A window that gets a border
public struct Place: Equatable, Sendable {
  public let window: Int
  public let mark: Mark
  public let bounds: CGRect
  /// The border isn't just above its window: another visible window is between them
  public let raise: Bool
}

/// `windows` from front to back; `borders` gives the window of each border there is, by the window it marks
public func places(in windows: [OnScreen], marks: [Mark], borders: [Int: Int]) -> [Place] {
  windows.enumerated().compactMap { i, w in
    guard w.layer == 0, w.alpha > 0, w.bounds.width > 150, w.bounds.height > 100,
          let mark = marks.first(where: { $0.pid == w.pid }) else { return nil }
    // Invisible ones don't count: in full screen, Claude's own title bar is one
    let above = windows[..<i].last { $0.alpha > 0 }
    return Place(window: w.id, mark: mark, bounds: w.bounds, raise: above == nil || borders[w.id] != above?.id)
  }
}

/// Where to put the border of one window. macOS shows a move at the next refresh of the display, so the border of a
/// window that moves steadily is aimed a little ahead.
public struct Follower: Sendable {
  static let lead = 0.008
  private var last: (time: Double, bounds: CGRect)?
  private var speed = CGVector.zero

  public init() {}

  public mutating func aim(at bounds: CGRect, now: Double) -> CGRect {
    if let l = last, l.bounds != bounds {
      let time = now - l.time
      // A resize, or a move seen only after a while, says nothing of a speed
      let steady = l.bounds.size == bounds.size && time > 0 && time < 0.03
      speed = steady ? CGVector(dx: (bounds.minX - l.bounds.minX) / time, dy: (bounds.minY - l.bounds.minY) / time) : .zero
      last = (now, bounds)
    } else if let l = last {
      if now - l.time > 0.012 { speed = .zero }
    } else {
      last = (now, bounds)
    }
    return bounds.offsetBy(dx: speed.dx * Self.lead, dy: speed.dy * Self.lead)
  }
}

/// Whether the helper's program is still the file it was started from
public struct ProgramFile: Sendable {
  public enum State: Sendable { case same, replaced, gone }
  private let id: UInt64
  private var missing = 0

  public init(id: UInt64) { self.id = id }

  /// `now`: the file's number on the disk, or nil if there is no file. An update can take it away for a moment.
  public mutating func check(_ now: UInt64?) -> State {
    guard let now else {
      missing += 1
      return missing > 1 ? .gone : .same
    }
    missing = 0
    return now == id ? .same : .replaced
  }
}
