import AppKit
import SetupCore
import UserNotifications

/// Notifies when there is something to do (docs/design.md, D57)
@MainActor final class NoticeDesk: NSObject, UNUserNotificationCenterDelegate {
  private let runner: ScriptRunner
  private let open: () -> Void
  private let newVersion: () -> String?
  private let claudeUpdate: () -> [Notice]
  private var timer: Timer?
  private var claude: FileStamp?
  private var checking: Task<Void, Never>?

  private static let claudeInfo = "/Applications/Claude.app/Contents/Info.plist"

  init(runner: ScriptRunner, newVersion: @escaping () -> String?, claudeUpdate: @escaping () -> [Notice], open: @escaping () -> Void) {
    self.runner = runner
    self.open = open
    self.newVersion = newVersion
    self.claudeUpdate = claudeUpdate
    super.init()
    UNUserNotificationCenter.current().delegate = self
  }

  /// Asks macOS once; afterwards it gives the answer the user gave
  static func isAllowed() async -> Bool {
    (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])) ?? false
  }

  func start() {
    guard timer == nil else { return }
    claude = FileStamp(Self.claudeInfo)
    let new = Timer(timeInterval: 20, repeats: true) { [weak self] _ in MainActor.assumeIsolated { self?.look() } }
    new.tolerance = 5
    RunLoop.main.add(new, forMode: .common)
    timer = new
    check(after: .seconds(60))
  }

  func stop() {
    timer?.invalidate()
    timer = nil
    checking?.cancel()
  }

  private func look() {
    let now = FileStamp(Self.claudeInfo)
    guard now != claude else { return }
    claude = now
    // A Claude that is updating itself is given time to reopen
    check(after: .seconds(60))
  }

  func check(after delay: Duration = .zero) {
    guard timer != nil else { return }
    checking?.cancel()
    checking = Task {
      try? await Task.sleep(for: delay)
      guard !Task.isCancelled, let result = try? await runner.run(ScriptCall("status.sh", ["--json"])), result.code == 0,
            let status = try? Status(json: Data(result.output.utf8)) else { return }
      let center = UNUserNotificationCenter.current(), all = Notice.all(status, newVersion: newVersion(), appName: AppName.of) + claudeUpdate()
      center.removeDeliveredNotifications(withIdentifiers: Notice.Kind.allCases.filter { k in !all.contains { $0.kind == k } }.map(\.rawValue))
      // Not remembered if they aren't allowed: it can still be given once they are
      guard await center.notificationSettings().authorizationStatus == .authorized else { return }
      for notice in Notice.new(all) {
        let content = UNMutableNotificationContent()
        content.title = notice.title
        content.body = notice.body
        content.sound = .default
        // The same identifier each time: a later one replaces it
        if (try? await center.add(UNNotificationRequest(identifier: notice.kind.rawValue, content: content, trigger: nil))) != nil {
          notice.remember()
        }
      }
    }
  }

  nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async {
    await MainActor.run { open() }
  }

  nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
    [.banner, .list, .sound]
  }
}
