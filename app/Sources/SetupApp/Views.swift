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
  let model: SetupModel
  @State private var adding = false
  @State private var editing: Status.Copy?
  @State private var removing: Removal?
  @State private var openProblem: String?
  @State private var backgroundProblem: String?
  @State private var askingBorders = false
  @State private var askingLinks = false

  var body: some View {
    VStack(alignment: .leading, spacing: 16) {
      if let current = model.guide.current, model.status != nil {
        GuideView(guide: model.guide, current: current, open: open)
      } else if let copy = model.guide.finished {
        FinishedView(copy: copy) { Task { openProblem = await model.openMain() } } dismiss: { model.guide.dismissFinished() }
      }
      list.frame(maxWidth: .infinity, maxHeight: .infinity)
      if let report = model.report, report.question == nil { ReportView(report: report, canChange: model.canChange) { model.dismissReport() } deleteData: {
        removing = Removal(name: $0.name, folder: $0.folder, installed: false)
      } }
      HStack {
        Spacer()
        if model.busy { ProgressView().controlSize(.small).accessibilityLabel("Working") }
        Button("Claude Usage") { NSWorkspace.shared.open(Links.usage) }
          .help("Opens Claude's usage page in your browser, for the account signed in there. That may not be a copy's account.")
        Button("Add a Second Claude…") { adding = true }
          .disabled(!model.canChange || model.status?.claude.installed != true)
          .keyboardShortcut("n")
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
    .frame(minWidth: 560, minHeight: isGuiding ? 620 : 440)
    .task { await model.refresh() }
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
    .sheet(isPresented: $adding) { AddView(model: model) }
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
    .alert("Send Claude links to the right Claude?", isPresented: $askingLinks) {
      Button("Turn On") { background { await model.setLinks(true) } }.keyboardShortcut(.defaultAction)
      Button("Cancel", role: .cancel) {}
    } message: {
      Text("SecundOh will open claude:// links in place of Claude. Connectors then sign in through your browser. "
        + "Don't turn this on if your organization has turned off Claude's links.")
    }
    .alert("It didn't work", isPresented: .isSet($backgroundProblem)) {} message: { Text(backgroundProblem ?? "") }
    .alert("Couldn't open it", isPresented: .isSet($openProblem)) {} message: { Text(openProblem ?? "") }
  }

  /// Runs one change, and shows why it failed if it did
  private func background(_ change: @escaping @MainActor () async -> String?) {
    Task { backgroundProblem = await change() }
  }

  /// What SecundOh goes on doing when its window is closed (D60)
  @ViewBuilder private func backgroundSection(_ status: Status) -> some View {
    Section {
      if let borders = status.borders {
        BackgroundRow(title: "Colored borders", detail: "A border and a label around each second Claude's windows, in its badge color",
                      isOn: borders.on, isStopped: borders.on && !borders.running, canChange: model.canChange) { on in
          if on, model.bordersNeedQuestion { askingBorders = true } else { background { await model.setBorders(on) } }
        }
      }
      BackgroundRow(title: "Send links to the right Claude",
                    detail: status.router.links == .other ? "Another app, \(status.router.linksApp), has Claude's links" : "Opens claude:// links in the Claude they are for",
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
        Picker("Sign-in links go to", selection: Binding(get: { status.router.signIn }, set: { choice in background { await model.setSignIn(choice) } })) {
          ForEach(status.router.signInOptions, id: \.self) { option in
            Text(option == "ask" ? "The Claude I choose each time" : option == "last" ? "The Claude used last" : option).tag(option)
          }
        }
        .disabled(!model.canChange)
      }
      BackgroundRow(title: "Notifications", detail: "When a Claude must be reopened or updated, or links stop working",
                    isOn: status.notifies, isStopped: false, canChange: model.canChange, change: notify)
    } header: {
      Text("Also when this window is closed")
    } footer: {
      Text("While one of these is on, SecundOh starts at login and keeps running, hidden.").font(.callout).fontWeight(.regular)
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
        Section("Main Claude") {
          if status.claude.installed {
            MainRow(claude: status.claude, canOpen: model.canChange) { Task { openProblem = await model.openMain() } }
          } else {
            Label("Claude isn't in the Applications folder. Install it to add a copy.", systemImage: "exclamationmark.triangle")
          }
        }
        Section("Second Claudes") {
          if status.copies.isEmpty {
            Text("None yet. Add one for your other account. Copies made by hand aren't listed.")
              .foregroundStyle(.secondary).padding(.vertical, 6)
          }
          ForEach(status.copies) { copy in
            CopyRow(copy: copy, version: status.claude.versionWords, canChange: model.canChange,
                    showSteps: model.guide.isWaiting(copy.data) ? { model.guide.show(copy.data) } : nil) { open(copy) } edit: { editing = copy } remove: {
              removing = Removal(name: copy.name, folder: copy.data, installed: true)
            }
          }
        }
        backgroundSection(status)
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

private struct BackgroundRow: View {
  let title, detail: String
  let isOn, isStopped, canChange: Bool
  let change: (Bool) -> Void

  var body: some View {
    HStack {
      Toggle(isOn: Binding(get: { isOn }, set: change)) {
        Text(title)
        Text(detail).font(.callout).foregroundStyle(.secondary)
      }
      .toggleStyle(.switch).controlSize(.small).disabled(!canChange)
      if isStopped { Button("Stopped: Start") { change(true) }.buttonStyle(.link).disabled(!canChange) }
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
      Button("Open", action: open).accessibilityLabel("Open Claude \(copy.name)")
      Button("Edit…", action: edit).disabled(!canChange || !copy.canEdit).accessibilityLabel("Edit Claude \(copy.name)")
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
      HStack {
        Spacer()
        Button("Cancel", role: .cancel) { dismiss() }.keyboardShortcut(.cancelAction)
        // Not the default button: Return must not remove anything
        Button(!deleting ? "Remove" : removal.installed ? "Remove and Delete Data" : "Delete Data", role: .destructive) {
          Task { await model.perform(.remove(name: removal.name, delete: delete)) }
          dismiss()
        }
        .disabled(!model.canChange || delete?.confirms(removal.name) == false)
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
          .lineLimit(1).minimumScaleFactor(0.4).foregroundStyle(.white).frame(width: 310 * scale)
      }
      .position(x: 696 * scale, y: (1024 - 328) * scale)
    }
    .task(id: base) { image = base.image }
    .accessibilityElement()
    .accessibilityLabel("Icon preview")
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

private struct AddView: View {
  let model: SetupModel
  @Environment(\.dismiss) private var dismiss
  @State private var name = ""
  @State private var badge = "C2"
  @State private var color = "#009E94"
  @State private var options = AddOptions()
  @State private var showsMore = false

  var body: some View {
    VStack(spacing: 0) {
      if options.icon { IconPreview(badge: badge, color: color, base: options.base).padding(.top, 16) }
      Form {
        Section {
          TextField("Name", text: $name, prompt: Text("Work"))
          if options.icon { LookFields(base: $options.base, badge: $badge, color: $color) }
          Text(model.isTaken(name) ? "You already have a Claude \(name). To change it, close this and click Edit."
            : "The name is 1 to 30 letters and digits, and can't be changed later.")
            .font(.footnote).foregroundStyle(model.isTaken(name) ? .primary : .secondary)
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
          }
        }
      }
      .formStyle(.grouped)
    }
    .frame(width: 440, height: (showsMore ? 488 : 388) + pictureRow(options.base, shown: options.icon))
    .toolbar {
      ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
      ToolbarItem(placement: .confirmationAction) {
        Button("Add") {
          Task { await model.perform(.add(name: name, badge: badge, color: color, options: options)) }
          dismiss()
        }
        .disabled(name.isEmpty || badge.isEmpty || model.isTaken(name) || !model.canChange)
      }
    }
  }

  private var shortName: String { name.isEmpty ? "work" : name.lowercased() }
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
    .frame(width: 420, height: 470 + pictureRow(new.base, shown: new.icon))
    .toolbar {
      ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
      ToolbarItem(placement: .confirmationAction) {
        Button("Save") {
          Task { await model.perform(.edit(copy, new)) }
          dismiss()
        }
        .disabled(new == CopySettings(of: copy) || new.badge.isEmpty || !model.canChange)
      }
    }
  }

  private var shownFolder: String { ((new.folder ?? copy.data) as NSString).abbreviatingWithTildeInPath }

  private var note: String {
    if new.folder != nil {
      return "Its chats and sign-in stay in \((copy.data as NSString).abbreviatingWithTildeInPath). Claude \(copy.name) "
        + "will use what is in the new folder: if it's empty, you sign in again."
    }
    return "Its data and sign-in aren't touched. A new icon restarts the Dock, which takes a second."
      + (copy.running == .no ? "" : " Quit and reopen Claude \(copy.name) afterwards to see it. To change its data folder, quit it first.")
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
