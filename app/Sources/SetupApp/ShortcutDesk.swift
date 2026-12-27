import AppKit
import Carbon.HIToolbox
import SetupCore

/// The shortcuts to go to each Claude (docs/design.md, D63). macOS tells SecundOh only of these keys, so this needs no
/// permission, and it never sees what else is typed.
@MainActor final class ShortcutDesk {
  private let runner: ScriptRunner
  private let links: LinkDesk
  private var status: Status?
  private var keys: [EventHotKeyRef] = []
  private var handler: EventHandlerRef?
  private var folders: [FileStamp?] = []
  private var timer: Timer?
  private var working = false

  private static let digits = [kVK_ANSI_1, kVK_ANSI_2, kVK_ANSI_3, kVK_ANSI_4, kVK_ANSI_5, kVK_ANSI_6, kVK_ANSI_7, kVK_ANSI_8, kVK_ANSI_9]
  private static let signature: OSType = 0x53636E64    // "Scnd"

  init(runner: ScriptRunner, links: LinkDesk) {
    self.runner = runner
    self.links = links
  }

  func start() {
    guard timer == nil else { return }
    var kind = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
    InstallEventHandler(GetApplicationEventTarget(), { _, event, desk in
      var id = EventHotKeyID()
      guard let desk, GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID), nil,
                                        MemoryLayout<EventHotKeyID>.size, nil, &id) == noErr else { return OSStatus(eventNotHandledErr) }
      let number = Int(id.id)
      MainActor.assumeIsolated { Unmanaged<ShortcutDesk>.fromOpaque(desk).takeUnretainedValue().pressed(number) }
      return noErr
    }, 1, &kind, Unmanaged.passUnretained(self).toOpaque(), &handler)
    // A Claude added or removed, also from Terminal, changes one of these folders
    let new = Timer(timeInterval: 3, repeats: true) { [weak self] _ in MainActor.assumeIsolated { self?.look() } }
    new.tolerance = 1
    RunLoop.main.add(new, forMode: .common)
    timer = new
    look()
  }

  func stop() {
    guard timer != nil else { return }
    timer?.invalidate()
    timer = nil
    folders = []
    register(0)
    if let handler { RemoveEventHandler(handler) }
    handler = nil
  }

  private func look() {
    let now = [User.home + "/Applications", "/Applications"].map { FileStamp($0) }
    guard now != folders else { return }
    folders = now
    Task {
      await read()
      if timer != nil, let status { register(Shortcuts.count(status)) }
    }
  }

  private func read() async {
    guard let result = try? await runner.run(ScriptCall("status.sh", ["--json"])), result.code == 0,
          let found = try? Status(json: Data(result.output.utf8)) else {
      folders = []    // tried again at the next look
      return
    }
    status = found
  }

  /// Only as many as there are Claudes: the other digits stay free for other apps
  private func register(_ count: Int) {
    guard count != keys.count else { return }
    keys.forEach { UnregisterEventHotKey($0) }
    keys = Self.digits.prefix(count).enumerated().compactMap { i, key in
      var ref: EventHotKeyRef?
      RegisterEventHotKey(UInt32(key), UInt32(controlKey | optionKey | cmdKey), EventHotKeyID(signature: Self.signature, id: UInt32(i + 1)),
                          GetApplicationEventTarget(), 0, &ref)
      return ref
    }
  }

  /// One at a time: a second press could otherwise open a Claude twice before the first is seen running
  private func pressed(_ number: Int) {
    guard !working, let status else { return }
    working = true
    Task {
      defer { working = false }
      do {
        switch Shortcuts.act(number, in: status, running: try await links.claudes()) {
        case .show(let pid): try links.show(pid)
        case .openMain:
          let result = try await runner.run(ScriptCall("open-main.sh"))
          if result.code != 0 { links.alert(ForWindow.words(result.errors)) }
        case .open(let app):
          _ = try await NSWorkspace.shared.openApplication(at: URL(filePath: app), configuration: .init())
          // Until its Claude is there to be found
          try await Task.sleep(for: .seconds(2))
        case nil: break
        }
      } catch {
        links.alert("\(Shortcuts.name(of: number, in: status)) couldn't be opened. Open it from SecundOh.")
      }
    }
  }
}
