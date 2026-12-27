import AppKit
import SetupCore
import SwiftUI

@main struct SecundOhApp: App {
  @NSApplicationDelegateAdaptor private var delegate: AppDelegate

  var body: some Scene {
    Window("SecundOh", id: "main") {
      if Place.isFine(app: Bundle.main.bundlePath, home: User.home) {
        CopiesView(model: delegate.model)
      } else {
        MoveView()
      }
    }
    .defaultSize(width: 560, height: 480)
  }
}

/// The user's home folder and name as macOS records them, not as the environment says
enum User {
  static let home = NSHomeDirectoryForUser(NSUserName()) ?? NSHomeDirectory()
  static let name = NSUserName()
}

@MainActor final class AppDelegate: NSObject, NSApplicationDelegate {
  let model = SetupModel(runner: ScriptRunner(
    scripts: (Bundle.main.resourceURL ?? Bundle.main.bundleURL).appending(path: "scripts"),
    environment: ScriptRunner.environment(home: User.home, user: User.name, temporaryFolder: NSTemporaryDirectory())))

  func applicationShouldTerminateAfterLastWindowClosed(_ app: NSApplication) -> Bool { true }

  // A change is never stopped halfway
  func applicationShouldTerminate(_ app: NSApplication) -> NSApplication.TerminateReply {
    guard model.busy else { return .terminateNow }
    Task {
      await model.whenIdle()
      app.reply(toApplicationShouldTerminate: true)
    }
    return .terminateLater
  }
}
