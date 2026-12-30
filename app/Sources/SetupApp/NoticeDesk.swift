import AppKit
import SetupCore
import UserNotifications

/// Notifies when there is something to do (docs/design.md, D57)
@MainActor final class NoticeDesk: NSObject, UNUserNotificationCenterDelegate {
  private let runner: ScriptRunner
  private let usage: UsageHistory
  private let open: (Notice.Kind?) -> Void
  private let newVersion: () -> String?
  private let claudeUpdate: () -> [Notice]
  private var timer: Timer?
  private var usageTimer: Timer?
  private var claude: FileStamp?
  private var checking: Task<Void, Never>?

  private static let claudeInfo = "/Applications/Claude.app/Contents/Info.plist"

  init(runner: ScriptRunner, usage: UsageHistory, newVersion: @escaping () -> String?, claudeUpdate: @escaping () -> [Notice], open: @escaping (Notice.Kind?) -> Void) {
    self.runner = runner
    self.usage = usage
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
    let often = Timer(timeInterval: 300, repeats: true) { [weak self] _ in MainActor.assumeIsolated { self?.checkUsage() } }
    often.tolerance = 30
    RunLoop.main.add(often, forMode: .common)
    usageTimer = often
    check(after: .seconds(60))
    checkUsage()
  }

  func stop() {
    timer?.invalidate()
    timer = nil
    usageTimer?.invalidate()
    usageTimer = nil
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
      let center = UNUserNotificationCenter.current()
      let all = Notice.all(status, newVersion: newVersion(), appName: AppName.of) + claudeUpdate()
      center.removeDeliveredNotifications(withIdentifiers: Notice.Kind.allCases.filter { k in !all.contains { $0.kind == k } }.map(\.rawValue))
      await give(Notice.new(all))
    }
  }

  /// A Claude near its weekly limit (D67)
  private func checkUsage() {
    Task {
      await usage.recordIfChanged()
      guard timer != nil else { return }
      await give(usage.warnings())
    }
  }

  private func give(_ notices: [Notice]) async {
    let center = UNUserNotificationCenter.current()
    // Not remembered if they aren't allowed: it can still be given once they are
    guard !notices.isEmpty, await center.notificationSettings().authorizationStatus == .authorized else { return }
    for notice in notices {
      let content = UNMutableNotificationContent()
      content.title = notice.title
      content.body = notice.body
      content.sound = .default
      if (try? await center.add(UNNotificationRequest(identifier: notice.identifier, content: content, trigger: nil))) != nil {
        notice.remember()
      }
    }
  }

  nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async {
    let kind = response.notification.request.identifier.split(separator: ".").first.flatMap { Notice.Kind(rawValue: String($0)) }
    await MainActor.run { open(kind) }
  }

  nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
    [.banner, .list, .sound]
  }
}
