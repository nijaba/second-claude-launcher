import Foundation
import SetupCore
import UserNotifications

/// The notification after a Claude update (D57)
enum Notifier {
  /// Asks macOS once; afterwards it gives the answer the user gave
  static func isAllowed() async -> Bool {
    (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])) ?? false
  }

  /// One check, for the login item. `delay`: a Claude that is updating itself is given time to reopen.
  static func check(_ runner: ScriptRunner, delay: Duration) async {
    try? await Task.sleep(for: delay)
    guard let result = try? await runner.run(ScriptCall("status.sh", ["--json"])), result.code == 0,
          let status = try? Status(json: Data(result.output.utf8)),
          let reminder = Reminder(status), Reminder.isNew(reminder.id) else { return }
    // Not remembered then: it can still be given once they are allowed
    guard await UNUserNotificationCenter.current().notificationSettings().authorizationStatus == .authorized else {
      return print("SecundOh's notifications aren't allowed.")
    }
    let content = UNMutableNotificationContent()
    content.title = reminder.title
    content.body = reminder.body
    content.sound = .default
    do {
      // The same identifier each time: a later one replaces it
      try await UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: "reopen", content: content, trigger: nil))
      Reminder.remember(reminder.id)
    } catch {
      print("The notification wasn't sent: \(error.localizedDescription)")
    }
  }
}
