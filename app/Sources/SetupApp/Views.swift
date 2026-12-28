import AppKit
import SetupCore
import SwiftUI

private let unofficial = "Unofficial: not made or supported by Anthropic."

struct MoveView: View {
  var body: some View {
    ContentUnavailableView {
      Label("Move SecundOh to Applications", systemImage: "folder")
    } description: {
      Text("Quit SecundOh, drag it to your Applications folder, then open it from there.")
    } actions: {
      Button("Quit") { NSApp.terminate(nil) }
    }
    .padding()
    .frame(minWidth: 460, minHeight: 280)
  }
}

struct CopiesView: View {
  @Bindable var model: SetupModel
  let updateItself: () -> Void
  @State private var editing: Status.Copy?
  @State private var removing: Removal?
  @State private var openProblem: String?
  @State private var backgroundProblem: String?
  @State private var askingBorders = false
  @State private var askingShortcuts = false
  @State private var askingLinks = false
  @State private var showingUsage = false

  var body: some View {
    VStack(alignment: .leading, spacing: 16) {
      if let new = model.update.newVersion { NewVersionView(version: new, update: model.update, canChange: model.canChange, install: updateItself) }
      // As for the switches below: in the list while the sign-in steps are shown
      if !isGuiding, ClaudeUpdateView.isNeeded(model.claudeUpdate) { GroupBox { claudeUpdate } }
      if let current = model.guide.current, model.status != nil {
        GuideView(guide: model.guide, current: current, open: open)
      } else if let copy = model.guide.finished {
        FinishedView(copy: copy) { Task { openProblem = await model.openMain() } } dismiss: { model.guide.dismissFinished() }
      }
      list.frame(maxWidth: .infinity, maxHeight: .infinity)
      // Always in sight, but for the sign-in steps, which leave no room for it: then it's in the list
      if !isGuiding, let status = model.status {
        GroupBox {
          VStack(alignment: .leading, spacing: 6) { backgroundRows(status) }.padding(6)
        } label: {
          Text(backgroundTitle).font(.headline).accessibilityAddTraits(.isHeader)
        }
      }
      if let report = model.report, report.question == nil { ReportView(report: report, canChange: model.canChange) { model.dismissReport() } deleteData: {
        removing = Removal(name: $0.name, folder: $0.folder, installed: false)
      } }
      HStack {
        Spacer()
        if model.busy { ProgressView().controlSize(.small).accessibilityLabel("Working") }
        Button("Claude Usage…") { showingUsage = true }.disabled(model.busy)
          .help("Shows how much of its plan's limits each account has used")
        Button("Add a Second Claude…") { model.wantsAdd = true }.disabled(!model.canAdd)
      }
      HStack(spacing: 4) {
        Text(Links.nameAndVersion(model.status)) + Text(" (trial) ·")
        Link("GitHub", destination: Links.repository).foregroundStyle(.link).help("Opens SecundOh's page on GitHub in your browser")
        Text("·")
        Link("Privacy", destination: Links.privacy).foregroundStyle(.link).help("Opens SecundOh's privacy policy in your browser")
        Text("· \(unofficial)")
      }
      .font(.caption).foregroundStyle(.secondary)
      .frame(maxWidth: .infinity)
    }
    .padding([.horizontal, .top], 20)
    .padding(.bottom, 12)
    .frame(minWidth: 560, minHeight: 710)
    .task { await model.refresh() }
    // As soon as the state is known: an earlier look may have been overtaken by a later one
    .onChange(of: model.canChange, initial: true) { _, can in if can { Task { await model.finishUpdate() } } }
    // The steps tick themselves
    .task(id: isGuiding) {
      while isGuiding, !Task.isCancelled {
        try? await Task.sleep(for: .seconds(2))
        await model.watch()
      }
    }
    .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
      Task { await model.refresh() }
    }
    .sheet(isPresented: $model.wantsAdd) { AddView(model: model) }
    .sheet(isPresented: Binding(get: { model.claudeUpdate.phase != .idle }, set: { _ in })) { ClaudeUpdateSheet(update: model.claudeUpdate) }
    .sheet(isPresented: $showingUsage) { UsageView(usage: model.usage) }
    .sheet(item: $editing) { EditView(model: model, copy: $0) }
    .sheet(item: $removing) { RemoveView(model: model, removal: $0) }
    .alert("Use a folder that already has files?", isPresented: .constant(model.report?.question != nil),
           presenting: model.report?.question) { question in
      Button("Use It") { Task { await model.perform(question.accepted) } }
      // Return and Escape both cancel
      Button("Cancel", role: .cancel) { model.dismissReport() }.keyboardShortcut(.defaultAction)
    } message: { question in
      Text("\(question.folder) already has files. Claude \(question.accepted.name) would keep its data there, next to them. "
        + "SecundOh never deletes that folder, even if you remove Claude \(question.accepted.name) and its data.")
    }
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
    .alert("SecundOh", isPresented: .isSet(Bindable(model.update).message)) {} message: { Text(model.update.message ?? "") }
    .alert("Claude update", isPresented: .isSet(Bindable(model.claudeUpdate).message)) {} message: { Text(model.claudeUpdate.message ?? "") }
    .alert("It didn't work", isPresented: .isSet($backgroundProblem)) {} message: { Text(backgroundProblem ?? "") }
    .alert("Couldn't open it", isPresented: .isSet($openProblem)) {} message: { Text(openProblem ?? "") }
  }

  /// Runs one change, and shows why it failed if it did
  private func background(_ change: @escaping @MainActor () async -> String?) {
    Task { backgroundProblem = await change() }
  }

  private let backgroundTitle = "In the background"

  /// What SecundOh goes on doing when its window is closed (D60). A list draws its own lines.
  @ViewBuilder private func backgroundRows(_ status: Status) -> some View {
    if let borders = status.borders {
      BackgroundRow(title: "Colored borders", detail: "A border and a label around each second Claude's windows, in its badge color",
                    isOn: borders.on, isStopped: borders.on && !borders.running, canChange: model.canChange) { on in
        if on, model.bordersNeedQuestion { askingBorders = true } else { background { await model.setBorders(on) } }
      }
      if !isGuiding { Divider() }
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
    if !isGuiding { Divider() }
    BackgroundRow(title: "Shortcuts", detail: "\(Shortcuts.words(for: 1)) goes to the main Claude, \(Shortcuts.words(for: 2)) and on to the others, in this order",
                  isOn: status.hasShortcuts, isStopped: false, canChange: model.canChange) { on in
      if on, model.shortcutsNeedQuestion { askingShortcuts = true } else { background { await model.setShortcuts(on) } }
    }
    if !isGuiding { Divider() }
    BackgroundRow(title: "Notifications", detail: "When a Claude must be reopened or updated, or links stop working",
                  isOn: status.notifies, isStopped: false, canChange: model.canChange, change: notify)
    if !isGuiding { Divider() }
    Text("While one of these is on, SecundOh starts at login and keeps running, with no window or Dock icon. "
      + "Quit then only closes the window: open SecundOh again to get it back.")
      .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
    if !isGuiding { Divider() }
    BackgroundRow(title: "Check for new versions of SecundOh", detail: "Asks GitHub once a day, while SecundOh runs",
                  isOn: model.update.isDaily, isStopped: false, canChange: true,
                  checkNow: model.update.isChecking || model.update.isInstalling ? nil : { Task { await model.update.check() } }) { on in
      model.update.isDaily = on
      if on { Task { await model.update.checkIfDue() } }
    }
  }

  private func notify(_ on: Bool) {
    background {
      if on, await !NoticeDesk.isAllowed() {
        return "macOS doesn't let SecundOh show notifications. Allow them in System Settings > Notifications > SecundOh, then turn this on again."
      }
      return await model.setNotifications(on)
    }
  }

  private var isGuiding: Bool { model.guide.current != nil }

  private var claudeUpdate: some View { ClaudeUpdateView(update: model.claudeUpdate, canChange: model.canChange) }

  @ViewBuilder private var list: some View {
    if let problem = model.statusProblem {
      ContentUnavailableView {
        Label("Couldn't check what is installed", systemImage: "exclamationmark.triangle")
      } description: {
        Text(problem)
      } actions: {
        Button("Try Again") { Task { await model.refresh() } }
      }
    } else if let status = model.status {
      List {
        if isGuiding, ClaudeUpdateView.isNeeded(model.claudeUpdate) { Section("Claude update") { claudeUpdate } }
        Section("Main Claude") {
          if status.claude.installed {
            MainRow(claude: status.claude, canOpen: model.canChange) { Task { openProblem = await model.openMain() } }
          } else {
            Label("Claude isn't in the Applications folder. Install it to add or open a second Claude.", systemImage: "exclamationmark.triangle")
          }
        }
        Section("Second Claudes") {
          if status.copies.isEmpty {
            Text("None yet. Add one for your other account. Those made by hand aren't listed.")
              .foregroundStyle(.secondary).padding(.vertical, 6)
          }
          if !status.toUpdate.isEmpty {
            HStack {
              Label("\(status.toUpdate.formatted(.list(type: .and))) can be updated. Settings and data are kept.", systemImage: "arrow.down.circle")
              Spacer()
              Button(status.toUpdate.count == 1 ? "Update" : "Update All") { Task { await model.perform(.update) } }.disabled(!model.canChange)
            }
            .padding(.vertical, 6)
          }
          ForEach(status.copies) { copy in
            CopyRow(copy: copy, version: status.claude.versionWords, canChange: model.canChange, hasClaude: status.claude.installed,
                    showSteps: model.guide.isWaiting(copy.data) ? { model.guide.show(copy.data) } : nil) { open(copy) } edit: { editing = copy } remove: {
              removing = Removal(name: copy.name, folder: copy.data, installed: true)
            }
          }
        }
        if isGuiding { Section(backgroundTitle) { backgroundRows(status) } }
      }
    } else {
      ProgressView("Checking what is installed…")
    }
  }

  // As a click in Finder does: the copy's own program decides what to do if it already runs
  private func open(_ copy: Status.Copy) {
    NSWorkspace.shared.openApplication(at: URL(filePath: copy.app), configuration: .init()) { _, error in
      let problem = error?.localizedDescription
      Task { @MainActor in
        openProblem = problem
        await model.refresh()
      }
    }
  }
}

/// After a Claude update (D54). The user does it: the app never quits a Claude.
private let reopenWords = "Claude was updated: quit and reopen it"

/// What a row says of a Claude: its icon, name, state, version and disk space
private struct Summary: View {
  let app, name, state: String
  let version: String
  let size: String?
  var note: String?
  var showSteps: (() -> Void)?

  var body: some View {
    Image(nsImage: NSWorkspace.shared.icon(forFile: app)).resizable().frame(width: 40, height: 40).accessibilityHidden(true)
    VStack(alignment: .leading) {
      Text(name).font(.headline)
      Text("\(state) · \(version)").font(.callout).foregroundStyle(.secondary)
      Text(size.map { "\($0) on disk" } ?? "Disk space unknown").font(.callout).foregroundStyle(.secondary)
      if let note { Label(note, systemImage: "arrow.triangle.2.circlepath").font(.callout) }
      if let showSteps { Button("Finish setting it up", action: showSteps).buttonStyle(.link).font(.callout) }
    }
  }
}

/// A newer SecundOh (D62)
private struct NewVersionView: View {
  let version: String
  let update: AppUpdate
  let canChange: Bool
  let install: () -> Void

  var body: some View {
    GroupBox {
      HStack(alignment: .firstTextBaseline) {
        VStack(alignment: .leading, spacing: 4) {
          Label("SecundOh \(version) is available", systemImage: "arrow.down.circle").font(.headline)
          Text(update.isInstalling ? "Getting and building it, which takes a few minutes. SecundOh then closes and opens again."
            : "SecundOh gets it, builds it with Xcode, then closes and opens again. Your Claudes keep running.")
            .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
          Link("What's new", destination: Links.releases).font(.callout)
        }
        Spacer()
        if update.isInstalling { ProgressView().controlSize(.small).accessibilityLabel("Updating") }
        else { Button("Update SecundOh", action: install).disabled(!canChange) }
      }
      .padding(6)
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
      Toggle(title, isOn: Binding(get: { isOn }, set: change))
        .toggleStyle(.switch).controlSize(.small).labelsHidden().disabled(!canChange).accessibilityHint(detail)
    }
    .padding(.vertical, 2)
  }
}

/// Only opened from here: Claude.app is never changed, so there is nothing to edit (D47)
private struct MainRow: View {
  let claude: Status.Claude
  let canOpen: Bool
  let open: () -> Void

  var body: some View {
    HStack(spacing: 12) {
      Summary(app: claude.app, name: "Claude", state: claude.running.words,
              version: claude.versionWords, size: claude.sizeWords, note: claude.mustReopen ? reopenWords : nil)
      Spacer()
      Button("Open", action: open).disabled(!canOpen).accessibilityLabel("Open the main Claude")
    }
    .padding(.vertical, 6)
  }
}

private struct CopyRow: View {
  let copy: Status.Copy
  let version: String
  let canChange: Bool
  /// Without Claude itself, it can only be removed
  let hasClaude: Bool
  /// Set when its first sign-in isn't finished, and its steps aren't shown
  let showSteps: (() -> Void)?
  let open: () -> Void
  let edit: () -> Void
  let remove: () -> Void

  var body: some View {
    HStack(spacing: 12) {
      Summary(app: copy.app, name: "Claude \(copy.name)", state: copy.stateWords,
              version: version, size: copy.sizeWords, note: copy.mustReopen ? reopenWords : copy.updateWords, showSteps: showSteps)
      Spacer()
      Button("Open", action: open).disabled(!hasClaude).accessibilityLabel("Open Claude \(copy.name)")
      Button("Edit…", action: edit).disabled(!canChange || !copy.canEdit || !hasClaude).accessibilityLabel("Edit Claude \(copy.name)")
        .help(copy.canEdit ? "Change its icon, terminal command and data folder" : "Made by a newer SecundOh: update this one first")
      Button("Remove…", action: remove).disabled(!canChange).accessibilityLabel("Remove Claude \(copy.name)")
    }
    .padding(.vertical, 6)
  }
}

private struct ReportView: View {
  let report: Report
  let canChange: Bool
  let dismiss: () -> Void
  let deleteData: (KeptData) -> Void

  var body: some View {
    GroupBox {
      VStack(alignment: .leading, spacing: 8) {
        HStack(alignment: .firstTextBaseline) {
          Label(report.succeeded ? "Done" : "It didn't work",
                systemImage: report.succeeded ? "checkmark.circle" : "exclamationmark.triangle").font(.headline)
          Spacer()
          Button("Dismiss", action: dismiss)
        }
        if report.next != .none { Text(report.next.advice(for: report.action.name)) }
        ScrollView {
          Text(report.message).font(.callout).textSelection(.enabled).frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(maxHeight: 110)
        if let kept = report.keptData {
          Button("Delete Its Data…") { deleteData(kept) }.disabled(!canChange)
        }
      }
      .padding(6)
    }
  }
}

/// A copy to remove, or one already removed whose data is still there
private struct Removal: Identifiable {
  let name, folder: String
  let installed: Bool
  var id: String { folder }
}

private struct RemoveView: View {
  let model: SetupModel
  let removal: Removal
  @Environment(\.dismiss) private var dismiss
  @State private var deleting: Bool
  @State private var typed = ""

  init(model: SetupModel, removal: Removal) {
    self.model = model
    self.removal = removal
    _deleting = State(initialValue: !removal.installed)
  }

  private var isRunning: Bool { removal.installed && model.status?.copies.first { $0.data == removal.folder }?.running == .yes }
  private var delete: DeleteData? { deleting ? DeleteData(folder: removal.folder, typed: typed) : nil }

  var body: some View {
    VStack(alignment: .leading, spacing: 14) {
      Text(removal.installed ? "Remove Claude \(removal.name)?" : "Delete the data of Claude \(removal.name)?").font(.headline)
      if removal.installed {
        Text("This removes the app and its terminal command. Its data stays in \(removal.folder), unless you delete it too.")
        Toggle("Also delete its data", isOn: $deleting)
      }
      if deleting {
        Label("This deletes its chats, sign-in and settings in \(removal.folder). It can't be undone.",
              systemImage: "exclamationmark.triangle")
        TextField("Type \(removal.name) to confirm", text: $typed).textFieldStyle(.roundedBorder).autocorrectionDisabled()
      }
      if isRunning {
        Label("Claude \(removal.name) is running. Quit it first, then come back here.", systemImage: "exclamationmark.triangle")
      }
      HStack {
        Spacer()
        Button("Cancel", role: .cancel) { dismiss() }.keyboardShortcut(.cancelAction)
        // Not the default button: Return must not remove anything
        Button(!deleting ? "Remove" : removal.installed ? "Remove and Delete Data" : "Delete Data", role: .destructive) {
          Task { await model.perform(.remove(name: removal.name, delete: delete)) }
          dismiss()
        }
        .disabled(!model.canChange || isRunning || delete?.confirms(removal.name) == false)
      }
    }
    .fixedSize(horizontal: false, vertical: true)
    .padding(20)
    .frame(width: 420)
  }
}

/// The icon as lib/icon.js draws it, for a quick look: same places and sizes, on a square of 1024
private struct IconPreview: View {
  let badge, color: String
  let base: BaseIcon
  @State private var image: NSImage?

  var body: some View {
    ZStack {
      if case .picture = base {
        ZStack {
          Color.white
          if let image { Image(nsImage: image).resizable().scaledToFill() }
        }
        .frame(width: 824 * scale, height: 824 * scale)
        .clipShape(RoundedRectangle(cornerRadius: 185 * scale))
      } else if let image {
        Image(nsImage: image).resizable()
      }
    }
    .frame(width: 72, height: 72)
    .overlay(alignment: .topLeading) {
      ZStack {
        Circle().fill(.white).frame(width: 400 * scale, height: 400 * scale)
        Circle().fill(Color(hex: color) ?? .gray).frame(width: 358 * scale, height: 358 * scale)
        Text(badge.prefix(3)).font(.system(size: [0, 228, 196, 144][min(badge.count, 3)] * scale, weight: .bold))
          .lineLimit(1).minimumScaleFactor(0.4).foregroundStyle(isLight ? .black : .white).frame(width: 310 * scale)
      }
      .position(x: 696 * scale, y: (1024 - 328) * scale)
    }
    .task(id: base) { image = base.image }
    .accessibilityElement()
    .accessibilityLabel("Icon preview, with the badge \(badge)")
  }

  // As lib/icon.js has it
  private var isLight: Bool {
    guard let c = NSColor(Color(hex: color) ?? .gray).usingColorSpace(.sRGB) else { return false }
    return 0.299 * c.redComponent + 0.587 * c.greenComponent + 0.114 * c.blueComponent > 0.65
  }

  private let scale: CGFloat = 72 / 1024
}

private let claudeApp = "/Applications/Claude.app"

extension BaseIcon {
  /// nil if it can't be read
  var image: NSImage? {
    switch self {
    case .claude: return NSWorkspace.shared.icon(forFile: claudeApp)
    case .orange:
      guard let bundle = Bundle(path: claudeApp), let name = bundle.infoDictionary?["CFBundleIconFile"] as? String,
            let resources = bundle.resourcePath else { return nil }
      return NSImage(contentsOfFile: "\(resources)/\(name)\(name.hasSuffix(".icns") ? "" : ".icns")")
    case .picture(let path): return NSImage(contentsOfFile: path)
    }
  }
}

/// Base icon, badge and color, as the add and edit forms show them
private struct LookFields: View {
  @Binding var base: BaseIcon
  /// What it was when the form opened: its picture comes back without choosing it again
  var before = BaseIcon.claude
  @Binding var badge: String
  @Binding var color: String

  private enum Kind { case claude, orange, picture }
  private var kind: Kind {
    switch base {
    case .claude: .claude
    case .orange: .orange
    case .picture: .picture
    }
  }

  var body: some View {
    Picker("Icon", selection: Binding(get: { kind }, set: choose)) {
      Text("Claude's current icon").tag(Kind.claude)
      Text("Claude's orange icon").tag(Kind.orange)
      Text("My own picture").tag(Kind.picture)
    }
    if case .picture(let path) = base {
      LabeledContent("Picture") {
        HStack {
          Text(base == before ? "The one it has" : (path as NSString).lastPathComponent).lineLimit(1).truncationMode(.middle)
          Button("Choose…", action: choosePicture).accessibilityLabel("Choose another picture")
        }
      }
    }
    TextField("Badge", text: $badge, prompt: Text("1 to 3 letters or digits"))
    ColorPicker("Badge color", selection: Binding(get: { Color(hex: color) ?? .gray }, set: { color = $0.hex ?? color }),
                supportsOpacity: false)
  }

  private func choose(_ kind: Kind) {
    switch kind {
    case .claude: base = .claude
    case .orange: base = .orange
    case .picture:
      if case .picture = before { base = before } else {
        // Once the menu has closed
        Task { @MainActor in choosePicture() }
      }
    }
  }

  private func choosePicture() {
    let panel = NSOpenPanel()
    panel.allowedContentTypes = [.image]
    panel.message = "Choose a picture. Its middle square becomes the icon, and SecundOh keeps a copy."
    panel.prompt = "Choose"
    if panel.runModal() == .OK, let url = panel.url { base = .picture(url.path) }
  }
}

/// The height that the forms need for the picture's row
private func pictureRow(_ base: BaseIcon, shown: Bool) -> CGFloat {
  if shown, case .picture = base { 38 } else { 0 }
}

private let badgeRule = "The badge is 1 to 3 letters (a to z) or digits."

/// A sheet doesn't follow its content when that grows, which would hide its buttons
private struct SheetFitter: NSViewRepresentable {
  /// Only so that this is called when it changes
  let height: CGFloat

  func makeNSView(context: Context) -> NSView { NSView() }

  func updateNSView(_ view: NSView, context: Context) {
    // Once the content has its new size
    Task { @MainActor in
      guard let window = view.window, window.isSheet, let content = window.contentView else { return }
      let change = content.fittingSize.height - content.frame.height
      guard abs(change) > 0.5 else { return }
      var frame = window.frame
      frame.origin.y -= change
      frame.size.height += change
      window.setFrame(frame, display: true)
    }
  }
}

private struct AddView: View {
  let model: SetupModel
  @Environment(\.dismiss) private var dismiss
  @State private var name = ""
  /// nil until the user types one: then it follows the name
  @State private var ownBadge: String?
  @State private var color: String
  @State private var options = AddOptions()
  @State private var showsMore = false

  init(model: SetupModel) {
    self.model = model
    _color = State(initialValue: model.status?.newColor ?? "#009E94")
  }

  private var badge: String { ownBadge ?? model.status?.newBadge(for: name) ?? "C2" }
  private var hasSetup: Bool { model.status?.claude.hasSetup == true }
  private var height: CGFloat { (showsMore ? hasSetup ? 570 : 488 : 388) + pictureRow(options.base, shown: options.icon) }

  var body: some View {
    VStack(spacing: 0) {
      if options.icon { IconPreview(badge: badge, color: color, base: options.base).padding(.top, 16) }
      Form {
        Section {
          TextField("Name", text: $name, prompt: Text("Work"))
          if options.icon { LookFields(base: $options.base, badge: Binding(get: { badge }, set: { ownBadge = $0 }), color: $color) }
          hint
        }
        Section {
          DisclosureGroup("More options", isExpanded: $showsMore) {
            Toggle("Icon with a badge", isOn: $options.icon)
            Toggle("Terminal command, claude-\(shortName)", isOn: $options.command)
            LabeledContent("Data folder") {
              HStack {
                Text(shownFolder).lineLimit(1).truncationMode(.middle).help(shownFolder)
                if options.folder != nil {
                  Button("Reset") { options.folder = nil }.accessibilityLabel("Use the usual data folder")
                }
                Button("Choose…", action: chooseFolder).accessibilityLabel("Choose the data folder")
              }
            }
            Text("It must be inside your home folder. Avoid Documents and Desktop, which may sync to iCloud.")
              .font(.footnote).foregroundStyle(.secondary).frame(maxWidth: .infinity, alignment: .leading)
            if hasSetup {
              Toggle("Copy instructions and skills from the main Claude", isOn: $options.copiesSetup)
              Text("For the Code tab: CLAUDE.md, rules, skills, agents, commands and output styles, as they are now. Later changes aren't shared. "
                + "A password or key written in one of them is copied too. Not copied: chats, sign-in, settings, plugins and connectors.")
                .font(.footnote).foregroundStyle(.secondary).frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
            }
          }
        }
      }
      .formStyle(.grouped)
    }
    .frame(width: 440, height: height)
    .background(SheetFitter(height: height))
    .toolbar {
      ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
      ToolbarItem(placement: .confirmationAction) {
        Button("Add") {
          Task { await model.perform(.add(name: name, badge: badge, color: color, options: options)) }
          dismiss()
        }
        .disabled(!Allowed.name(name) || !Allowed.badge(badge) || model.isTaken(name) || !model.canChange)
      }
    }
  }

  /// Stands out once something typed can't be used
  private var hint: some View {
    let isWrong = model.isTaken(name) || !(name.isEmpty || Allowed.name(name))
    let badgeIsWrong = options.icon && !Allowed.badge(badge)
    return Group {
      if model.isTaken(name) { Text("You already have a Claude \(name). To change it, close this and click Edit.") }
      else if badgeIsWrong && !isWrong { Text(badgeRule) }
      else { Text("The name is 1 to 30 letters (a to z) and digits, with no spaces. It can't be changed later.") }
    }
    .font(.footnote).foregroundStyle(isWrong || badgeIsWrong ? .primary : .secondary)
  }

  private var shortName: String { name.isEmpty ? "work" : Allowed.name(name) ? name.lowercased() : "…" }
  private var shownFolder: String {
    options.folder.map { ($0 as NSString).abbreviatingWithTildeInPath } ?? "~/.claude-instances/\(shortName)"
  }

  private func chooseFolder() {
    if let folder = chosenFolder() { options.folder = folder }
  }
}

@MainActor private func chosenFolder() -> String? {
  let panel = NSOpenPanel()
  panel.canChooseFiles = false
  panel.canChooseDirectories = true
  panel.canCreateDirectories = true
  panel.showsHiddenFiles = true
  panel.directoryURL = URL(filePath: User.home)
  panel.message = "Choose a folder for this Claude's data, or make a new one."
  panel.prompt = "Choose"
  return panel.runModal() == .OK ? panel.url?.path : nil
}

private struct EditView: View {
  let model: SetupModel
  let copy: Status.Copy
  @Environment(\.dismiss) private var dismiss
  @State private var new: CopySettings

  init(model: SetupModel, copy: Status.Copy) {
    self.model = model
    self.copy = copy
    _new = State(initialValue: CopySettings(of: copy))
  }

  var body: some View {
    VStack(spacing: 0) {
      if new.icon { IconPreview(badge: new.badge, color: new.color, base: new.base).padding(.top, 16) }
      Form {
        LabeledContent("Name", value: "Claude \(copy.name)")
        Toggle("Icon with a badge", isOn: $new.icon)
        if new.icon { LookFields(base: $new.base, before: copy.base, badge: $new.badge, color: $new.color) }
        Toggle("Terminal command, claude-\(copy.name.lowercased())", isOn: $new.command)
        LabeledContent("Data folder") {
          HStack {
            Text(shownFolder).lineLimit(1).truncationMode(.middle).help(shownFolder)
            if new.folder != nil { Button("Reset") { new.folder = nil }.accessibilityLabel("Keep the data folder it has") }
            Button("Choose…") {
              if let folder = chosenFolder() { new.folder = folder == copy.data ? nil : folder }
            }
            .disabled(copy.running != .no).accessibilityLabel("Choose another data folder")
          }
        }
        Text(note).font(.footnote).foregroundStyle(.secondary)
      }
      .formStyle(.grouped)
    }
    .frame(width: 420, height: height)
    .background(SheetFitter(height: height))
    .toolbar {
      ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
      ToolbarItem(placement: .confirmationAction) {
        Button("Save") {
          Task { await model.perform(.edit(copy, new)) }
          dismiss()
        }
        .disabled(new == CopySettings(of: copy) || !Allowed.badge(new.badge) || !model.canChange)
      }
    }
  }

  private var shownFolder: String { ((new.folder ?? copy.data) as NSString).abbreviatingWithTildeInPath }

  private var height: CGFloat { 470 + pictureRow(new.base, shown: new.icon) }

  private var note: String {
    if new.icon && !Allowed.badge(new.badge) { return badgeRule }
    if new.folder != nil {
      return "Its chats and sign-in stay in \((copy.data as NSString).abbreviatingWithTildeInPath). Claude \(copy.name) "
        + "will use what is in the new folder: if it's empty, you sign in again."
    }
    return "Its data and sign-in aren't touched. A new icon restarts the Dock, which takes a second."
      + (copy.running == .no ? "" : " Quit and reopen Claude \(copy.name) afterwards to see it. To change its data folder, quit it first.")
  }
}

/// What the user calls an app, from its bundle ID
enum AppName {
  static func of(_ id: String) -> String {
    guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: id) else { return "Another app (\(id))" }
    return FileManager.default.displayName(atPath: url.path)
  }
}

extension Color {
  init?(hex: String) {
    guard hex.count == 7, hex.hasPrefix("#"), let n = UInt32(hex.dropFirst(), radix: 16) else { return nil }
    self.init(.sRGB, red: Double(n >> 16 & 255) / 255, green: Double(n >> 8 & 255) / 255, blue: Double(n & 255) / 255)
  }

  /// "#RRGGBB", as the scripts take it
  var hex: String? {
    guard let c = NSColor(self).usingColorSpace(.sRGB) else { return nil }
    let parts = [c.redComponent, c.greenComponent, c.blueComponent].map { Int((min(max($0, 0), 1) * 255).rounded()) }
    return String(format: "#%02X%02X%02X", parts[0], parts[1], parts[2])
  }
}

private extension Binding where Value == Bool {
  /// True while the value is there; setting it to false clears the value
  static func isSet<T: Sendable>(_ value: Binding<T?>) -> Binding<Bool> {
    Binding(get: { value.wrappedValue != nil }, set: { if !$0 { value.wrappedValue = nil } })
  }
}
