import AppKit
import BordersCore

// The helper that draws the colored borders (docs/design.md, "Colored borders"). borders.sh starts it at login. It needs
// no permission, keeps nothing and sends nothing.

extension NSColor {
  convenience init(rgb: UInt32) {
    self.init(srgbRed: CGFloat(rgb >> 16 & 255) / 255, green: CGFloat(rgb >> 8 & 255) / 255, blue: CGFloat(rgb & 255) / 255, alpha: 1)
  }
}

/// The border and the label, drawn inside the window's edge
final class BorderView: NSView {
  var mark: Mark { didSet { needsDisplay = true } }

  init(_ mark: Mark) {
    self.mark = mark
    super.init(frame: .zero)
  }

  required init?(coder: NSCoder) { nil }

  override func draw(_ dirtyRect: NSRect) {
    let color = NSColor(rgb: mark.color), width = 4.0, radius = 15.0
    let border = NSBezierPath(roundedRect: bounds.insetBy(dx: width / 2, dy: width / 2), xRadius: radius, yRadius: radius)
    border.lineWidth = width
    color.setStroke()
    border.stroke()
    // Black on a light color, white on a dark one
    let light = 0.299 * color.redComponent + 0.587 * color.greenComponent + 0.114 * color.blueComponent > 0.65
    let label = NSAttributedString(string: mark.name, attributes: [
      .font: NSFont.systemFont(ofSize: 11, weight: .semibold), .foregroundColor: light ? NSColor.black : NSColor.white,
    ])
    let size = label.size()
    let box = NSRect(x: bounds.midX - size.width / 2 - 10, y: bounds.maxY - size.height - 6, width: size.width + 20, height: size.height + 6)
    color.setFill()
    NSBezierPath(roundedRect: box, xRadius: 6, yRadius: 6).fill()
    label.draw(at: NSPoint(x: box.minX + 10, y: box.minY + 3))
  }
}

/// The border of one window
@MainActor final class Border {
  let window = NSWindow(contentRect: .zero, styleMask: .borderless, backing: .buffered, defer: false)
  let view: BorderView
  private var follower = Follower()
  private var frame = CGRect.null

  init(_ mark: Mark) {
    view = BorderView(mark)
    window.isOpaque = false
    window.backgroundColor = .clear
    window.hasShadow = false
    window.ignoresMouseEvents = true
    window.isReleasedWhenClosed = false
    window.animationBehavior = .none
    window.isExcludedFromWindowsMenu = true
    // It belongs to the Space it is first shown in, as the window it marks does, so both slide away together
    window.collectionBehavior = [.fullScreenAuxiliary, .ignoresCycle, .transient]
    window.contentView = view
    window.setAccessibilityElement(false)
  }

  /// Returns whether the window it marks has moved
  func follow(_ bounds: CGRect, now: Double) -> Bool {
    let aim = follower.aim(at: bounds, now: now)
    // macOS lists windows from the top left of the first display, and places them from its bottom left
    let top = NSScreen.screens.first?.frame.maxY ?? 0
    let new = CGRect(x: aim.minX, y: top - aim.maxY, width: aim.width, height: aim.height)
    guard new != frame else { return false }
    if new.size == frame.size {
      window.setFrameOrigin(new.origin)
    } else {
      window.setFrame(new, display: false)
      view.needsDisplay = true
    }
    frame = new
    return true
  }
}

@MainActor final class Helper {
  private var marks: [Mark] = []
  private var borders: [Int: Border] = [:]
  private var slow, fast: DispatchSourceTimer?
  private var steps = 0
  private var movedAt = 0.0
  private var searching = false, searchAgain = false
  private var searchedAt = 0.0
  private var appsChanged: Date?
  private var program: ProgramFile
  private let fixed: [Mark]

  private static let programPath = Bundle.main.executablePath ?? CommandLine.arguments[0]
  private static let apps = (NSHomeDirectoryForUser(NSUserName()) ?? NSHomeDirectory()) + "/Applications"
  // SecundOh.app/Contents/Helpers/SecundOhBorders.app
  private static let scripts = Bundle.main.bundleURL.deletingLastPathComponent().deletingLastPathComponent().appending(path: "Resources/scripts")

  private static func number(of path: String) -> UInt64? {
    (try? FileManager.default.attributesOfItem(atPath: path))?[.systemFileNumber] as? UInt64
  }

  init(fixed: [Mark] = []) {
    self.fixed = fixed
    program = ProgramFile(id: Self.number(of: Self.programPath) ?? 0)
  }

  func start() {
    let center = NSWorkspace.shared.notificationCenter
    for name in [NSWorkspace.didLaunchApplicationNotification, NSWorkspace.didTerminateApplicationNotification] {
      center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
        MainActor.assumeIsolated {
          self?.search()
          // A launcher becomes Claude only a moment after it is opened
          for wait in [1.0, 4.0] { DispatchQueue.main.asyncAfter(deadline: .now() + wait) { self?.search() } }
        }
      }
    }
    for name in [NSWorkspace.didActivateApplicationNotification, NSWorkspace.activeSpaceDidChangeNotification] {
      center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
        MainActor.assumeIsolated { self?.wake() }
      }
    }
    // A click may start a move. Where it was isn't looked at.
    NSEvent.addGlobalMonitorForEvents(matching: .leftMouseDown) { [weak self] _ in self?.wake() }
    let care = Timer(timeInterval: 5, repeats: true) { [weak self] _ in MainActor.assumeIsolated { self?.lookAround() } }
    care.tolerance = 1
    RunLoop.main.add(care, forMode: .common)
    lookAround()
  }

  /// Every 5 seconds: is this still the installed program, and could the Claudes have changed?
  private func lookAround() {
    if fixed.isEmpty {
      switch program.check(Self.number(of: Self.programPath)) {
      case .same: break
      case .replaced: exit(1)    // launchd starts the new one
      case .gone: exit(0)
      }
    }
    let changed = (try? FileManager.default.attributesOfItem(atPath: Self.apps))?[.modificationDate] as? Date
    if changed != appsChanged || CACurrentMediaTime() - searchedAt > 60 {
      appsChanged = changed
      search()
    }
  }

  // MARK: Which Claudes run

  private func search() {
    guard fixed.isEmpty else { return show(fixed) }
    guard !searching else { searchAgain = true; return }
    searching = true
    searchedAt = CACurrentMediaTime()
    let script = Self.scripts.appending(path: "lib/marks.zsh").path
    Task {
      let found = await Task.detached { Self.run(script) }.value
      searching = false
      // Without an answer, what was known stays
      if let found { show(found) }
      if searchAgain {
        searchAgain = false
        search()
      }
    }
  }

  nonisolated private static func run(_ script: String) -> [Mark]? {
    let process = Process(), output = Pipe()
    process.executableURL = URL(filePath: "/bin/zsh")
    process.arguments = ["-f", script]
    process.environment = ["HOME": NSHomeDirectoryForUser(NSUserName()) ?? NSHomeDirectory(), "PATH": "/usr/bin:/bin:/usr/sbin:/sbin"]
    process.currentDirectoryURL = URL(filePath: "/")
    process.standardInput = FileHandle.nullDevice
    process.standardOutput = output
    process.standardError = FileHandle.nullDevice
    guard (try? process.run()) != nil else { return nil }
    let text = String(decoding: output.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
    process.waitUntilExit()
    return process.terminationReason == .exit && process.terminationStatus == 0 ? Mark.list(text) : nil
  }

  private func show(_ found: [Mark]) {
    guard found != marks else { return }
    marks = found
    look()
    if marks.isEmpty {
      slow?.cancel()
      slow = nil
    } else if slow == nil {
      slow = timer(every: .milliseconds(100), leeway: .milliseconds(30)) { [weak self] in if self?.fast == nil { self?.look() } }
    }
  }

  // MARK: Where their windows are

  private func timer(every time: DispatchTimeInterval, leeway: DispatchTimeInterval, _ act: @escaping @MainActor () -> Void) -> DispatchSourceTimer {
    let t = DispatchSource.makeTimerSource(flags: leeway == .nanoseconds(0) ? .strict : [], queue: .main)
    t.schedule(deadline: .now(), repeating: time, leeway: leeway)
    t.setEventHandler { MainActor.assumeIsolated(act) }
    t.resume()
    return t
  }

  /// All windows on the screen: which to mark, and in what order they are
  private func look() {
    let list = marks.isEmpty ? [] : CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]]
    // No answer, as while the screen is locked: nothing is known, so nothing changes
    guard let list else { return }
    let now = CACurrentMediaTime()
    let found = places(in: list.compactMap(OnScreen.init), marks: marks, borders: borders.mapValues { $0.window.windowNumber })
    for place in found {
      let known = borders[place.window]
      let border = known ?? Border(place.mark)
      borders[place.window] = border
      if border.view.mark != place.mark { border.view.mark = place.mark }
      if border.follow(place.bounds, now: now), known != nil { wake() }
      if place.raise { border.window.order(.above, relativeTo: place.window) }
    }
    let seen = Set(found.map(\.window)), marked = Set(marks.map(\.pid))
    for (id, border) in borders where !seen.contains(id) {
      // In another Space, its border is there with it. Minimized, hidden or closed: the border is alone here.
      if !border.window.isOnActiveSpace, exists(id, marked) { continue }
      border.window.orderOut(nil)
      borders[id] = nil
    }
  }

  private func exists(_ id: Int, _ marked: Set<Int>) -> Bool { describe([id]).contains { marked.contains($0.pid) } }

  private func describe(_ ids: [Int]) -> [OnScreen] {
    var pointers = ids.map { UnsafeRawPointer(bitPattern: $0) }
    guard !pointers.isEmpty, let array = CFArrayCreate(nil, &pointers, pointers.count, nil) else { return [] }
    return (CGWindowListCreateDescriptionFromArray(array) as? [[String: Any]] ?? []).compactMap(OnScreen.init)
  }

  /// Follows closely for as long as something moves
  private func wake() {
    guard !marks.isEmpty else { return }
    movedAt = CACurrentMediaTime()
    if fast == nil { fast = timer(every: .milliseconds(2), leeway: .nanoseconds(0)) { [weak self] in self?.step() } }
  }

  /// The quick part: only the windows already marked
  private func step() {
    steps += 1
    let now = CACurrentMediaTime()
    for w in describe(Array(borders.keys)) where borders[w.id]?.follow(w.bounds, now: now) == true { movedAt = now }
    if steps % 25 == 0 { look() }
    if now - movedAt > 0.5, NSEvent.pressedMouseButtons & 1 == 0 {
      fast?.cancel()
      fast = nil
      look()
    }
  }
}

@main struct Borders {
  static func main() {
    var fixed: [Mark] = []
    #if DEBUG
    // For trying it on a test window: SecundOhBorders --mark <process ID>
    let a = CommandLine.arguments
    if a.count == 3, a[1] == "--mark", let pid = Int(a[2]) { fixed = [Mark(pid: pid, name: "Test window", color: 0x009E94)] }
    #endif
    let app = NSApplication.shared
    app.setActivationPolicy(.accessory)
    let helper = Helper(fixed: fixed)
    helper.start()
    withExtendedLifetime(helper) { app.run() }
  }
}
