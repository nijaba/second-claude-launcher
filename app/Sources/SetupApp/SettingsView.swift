import AppKit
import SetupCore
import SwiftUI

/// What SecundOh does in the background, and its own new versions (docs/design.md, D60, D62, D69)
struct SettingsView: View {
  let model: SetupModel
  /// Its answer, or a new version, is shown in the main window
  let checkNow: () -> Void
  @State private var backgroundProblem: String?
  @State private var askingBorders = false
  @State private var askingShortcuts = false
  @State private var askingLinks = false

  var body: some View {
    VStack(alignment: .leading, spacing: 16) {
      if let status = model.status {
        GroupBox {
          VStack(alignment: .leading, spacing: 6) { backgroundRows(status) }.padding(6)
        } label: {
          Text("In the background").font(.headline).accessibilityAddTraits(.isHeader)
        }
      } else if let problem = model.statusProblem {
        Label(problem, systemImage: "exclamationmark.triangle").fixedSize(horizontal: false, vertical: true)
      } else {
        ProgressView("Checking what is installed…").frame(maxWidth: .infinity)
      }
      GroupBox { updateRow.padding(6) }
    }
    .padding(20)
    .frame(width: 560)
    .fixedSize(horizontal: false, vertical: true)
    .alert("windOh marks your second Claudes too", isPresented: $askingBorders) {
      Button("Turn On Anyway") { background { await model.setBorders(true) } }
      Button("Cancel", role: .cancel) {}.keyboardShortcut(.defaultAction)
    } message: {
      Text("You would see two borders. To use SecundOh's, first turn off Second Claude in windOh's settings. SecundOh doesn't change windOh.")
    }
    .alert("windOh has these shortcuts too", isPresented: $askingShortcuts) {
      Button("Turn On Anyway") { background { await model.setShortcuts(true) } }
      Button("Cancel", role: .cancel) {}.keyboardShortcut(.defaultAction)
    } message: {
      Text("Both would answer. To use SecundOh's, first clear the shortcuts of Second Claude in windOh's settings. SecundOh doesn't change windOh.")
    }
    .alert("Send links to the right Claude?", isPresented: $askingLinks) {
      Button("Turn On") { background { await model.setLinks(true) } }.keyboardShortcut(.defaultAction)
      Button("Cancel", role: .cancel) {}
    } message: {
      Text("SecundOh will receive the links that open in Claude (they start with claude://) and pass each one to one of your Claudes. "
        + "It asks you which Claude a sign-in link is for.\n\nWhile this is on, connectors sign in through your browser instead of inside Claude. "
        + "Don't turn it on if your organization has turned off Claude's links.")
    }
    .alert("It didn't work", isPresented: .isSet($backgroundProblem)) {} message: { Text(backgroundProblem ?? "") }
  }

  /// Runs one change, and shows why it failed if it did
  private func background(_ change: @escaping @MainActor () async -> String?) {
    Task { backgroundProblem = await change() }
  }

  private var updateRow: some View {
    BackgroundRow(title: "Check for new versions of SecundOh", detail: "Asks GitHub once a day, while SecundOh runs",
                  isOn: model.update.isDaily, isStopped: false, canChange: true,
                  checkNow: model.update.isChecking || model.update.isInstalling ? nil : checkNow) { on in
      model.update.isDaily = on
      if on { Task { await model.update.checkIfDue() } }
    }
  }

  /// What SecundOh goes on doing when its window is closed (D60)
  @ViewBuilder private func backgroundRows(_ status: Status) -> some View {
    if let borders = status.borders {
      BackgroundRow(title: "Colored borders", detail: "A border and a label around each second Claude's windows, in its badge color",
                    isOn: borders.on, isStopped: borders.on && !borders.running, canChange: model.canChange) { on in
        if on, model.bordersNeedQuestion { askingBorders = true } else { background { await model.setBorders(on) } }
      }
      Divider()
    }
    BackgroundRow(title: "Send links to the right Claude",
                  detail: status.router.links == .other
                    ? "\(AppName.of(status.router.linksApp)) has Claude's links now. To get them back, quit and reopen Claude."
                    : "Opens claude:// links in the Claude they are for",
                  isOn: status.router.installed, isStopped: status.router.installed && !status.router.running,
                  canChange: model.canChange && (status.router.installed || status.router.canTurnOn)) { on in
      if on, !status.router.installed { askingLinks = true } else { background { await model.setLinks(on) } }
    }
    if status.router.isEarlierApp {
      HStack {
        Text("Claude Link Router, an app of its own, still does this.").font(.callout).foregroundStyle(.secondary)
        Spacer()
        Button("Move Into SecundOh") { background { await model.setLinks(true) } }.disabled(!model.canChange)
      }
    } else if status.router.installed {
      HStack {
        Text("Sign-in links go to").accessibilityHidden(true)
        Spacer()
        Picker("Sign-in links go to", selection: Binding(get: { status.router.signIn }, set: { choice in background { await model.setSignIn(choice) } })) {
          ForEach(status.router.signInOptions, id: \.self) { option in
            Text(option == "ask" ? "The Claude I choose each time" : option == "last" ? "The Claude used last" : option).tag(option)
          }
        }
        .labelsHidden().fixedSize().disabled(!model.canChange)
      }
    }
    Divider()
    BackgroundRow(title: "Shortcuts", detail: "\(Shortcuts.words(for: 1)) goes to the main Claude, \(Shortcuts.words(for: 2)) and on to the others, in this order",
                  isOn: status.hasShortcuts, isStopped: false, canChange: model.canChange) { on in
      if on, model.shortcutsNeedQuestion { askingShortcuts = true } else { background { await model.setShortcuts(on) } }
    }
    Divider()
    BackgroundRow(title: "Notifications", detail: "When a Claude needs you, nears its weekly limit, or links stop working",
                  isOn: status.notifies, isStopped: false, canChange: model.canChange, change: notify)
    Divider()
    Text("While one of these is on, SecundOh starts at login and keeps running, with no window or Dock icon. "
      + "Quit then only closes the window: open SecundOh again to get it back.")
      .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
  }

  private func notify(_ on: Bool) {
    background {
      if on, await !NoticeDesk.isAllowed() {
        return "macOS doesn't let SecundOh show notifications. Allow them in System Settings > Notifications > SecundOh, then turn this on again."
      }
      return await model.setNotifications(on)
    }
  }

}

private struct BackgroundRow: View {
  let title, detail: String
  let isOn, isStopped, canChange: Bool
  var checkNow: (() -> Void)?
  let change: (Bool) -> Void

  var body: some View {
    HStack {
      VStack(alignment: .leading) {
        Text(title)
        Text(detail).font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
      }
      .accessibilityHidden(true)
      Spacer()
      if isStopped {
        Text("Not running.").font(.callout)
        Button("Start") { change(true) }.disabled(!canChange).accessibilityLabel("Start \(title)")
      }
      if let checkNow { Button("Check Now", action: checkNow) }
      Toggle(title, isOn: Binding(get: { isOn }, set: { change($0) }))
        .toggleStyle(.switch).controlSize(.small).labelsHidden().disabled(!canChange).accessibilityHint(detail)
    }
    .padding(.vertical, 2)
  }
}
