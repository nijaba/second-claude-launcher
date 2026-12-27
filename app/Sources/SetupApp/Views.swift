import AppKit
import SetupCore
import SwiftUI

private let unofficial = "Unofficial: not made or supported by Anthropic."

struct MoveView: View {
  var body: some View {
    ContentUnavailableView {
      Label("Move Secundau to Applications", systemImage: "folder")
    } description: {
      Text("Quit Secundau, drag it to your Applications folder, then open it from there.")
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
  @State private var removing: Removal?
  @State private var openProblem: String?

  var body: some View {
    VStack(alignment: .leading, spacing: 16) {
      list.frame(maxWidth: .infinity, maxHeight: .infinity)
      if let report = model.report { ReportView(report: report, canChange: model.canChange) { model.dismissReport() } deleteData: {
        removing = Removal(name: $0.name, folder: $0.folder, installed: false)
      } }
      HStack {
        Text("Trial version. \(unofficial)").font(.footnote).foregroundStyle(.secondary)
        Spacer()
        if model.busy { ProgressView().controlSize(.small).accessibilityLabel("Working") }
        Button("Add a Second Claude…") { adding = true }
          .disabled(!model.canChange || model.status?.claude.installed != true)
          .keyboardShortcut("n")
      }
    }
    .padding(20)
    .frame(minWidth: 480, minHeight: 360)
    .task { await model.refresh() }
    .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
      Task { await model.refresh() }
    }
    .sheet(isPresented: $adding) { AddView(model: model) }
    .sheet(item: $removing) { RemoveView(model: model, removal: $0) }
    .alert("Couldn't open it", isPresented: .isSet($openProblem)) {} message: { Text(openProblem ?? "") }
  }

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
      if !status.claude.installed {
        Label("Claude isn't in the Applications folder. Install it to add a copy.", systemImage: "exclamationmark.triangle")
      }
      if status.copies.isEmpty {
        ContentUnavailableView("No second Claude yet", systemImage: "square.on.square",
                               description: Text("Add one for your other account. Copies made by hand aren't listed."))
      } else {
        List(status.copies) { copy in
          CopyRow(copy: copy, canChange: model.canChange) { open(copy) } remove: {
            removing = Removal(name: copy.name, folder: copy.data, installed: true)
          }
        }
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

private struct CopyRow: View {
  let copy: Status.Copy
  let canChange: Bool
  let open: () -> Void
  let remove: () -> Void

  var body: some View {
    HStack(spacing: 12) {
      Image(nsImage: NSWorkspace.shared.icon(forFile: copy.app)).resizable().frame(width: 40, height: 40)
        .accessibilityHidden(true)
      VStack(alignment: .leading) {
        Text("Claude \(copy.name)").font(.headline)
        Text("\(copy.stateWords) · \(copy.version.isEmpty ? "made by an earlier version" : "version \(copy.version)")")
          .font(.callout).foregroundStyle(.secondary)
      }
      Spacer()
      Button("Open", action: open).accessibilityLabel("Open Claude \(copy.name)")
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

private struct AddView: View {
  let model: SetupModel
  @Environment(\.dismiss) private var dismiss
  @State private var name = ""
  @State private var badge = "C2"
  @State private var color = "#009E94"

  var body: some View {
    Form {
      TextField("Name", text: $name, prompt: Text("Work"))
      TextField("Badge", text: $badge)
      TextField("Color", text: $color)
      Text("The name is 1 to 30 letters and digits, and can't be changed later. The badge has 1 to 3.")
        .font(.footnote).foregroundStyle(.secondary)
    }
    .formStyle(.grouped)
    .frame(width: 400, height: 220)
    .toolbar {
      ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
      ToolbarItem(placement: .confirmationAction) {
        Button("Add") {
          Task { await model.perform(.add(name: name, badge: badge, color: color)) }
          dismiss()
        }
        .disabled(name.isEmpty || !model.canChange)
      }
    }
  }
}

private extension Binding where Value == Bool {
  /// True while the value is there; setting it to false clears the value
  static func isSet<T: Sendable>(_ value: Binding<T?>) -> Binding<Bool> {
    Binding(get: { value.wrappedValue != nil }, set: { if !$0 { value.wrappedValue = nil } })
  }
}
