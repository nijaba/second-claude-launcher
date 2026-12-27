import SetupCore
import SwiftUI

/// The first sign-in of a copy, step by step (docs/design.md, D53)
struct GuideView: View {
  let guide: SignInGuide
  let current: SignInGuide.Current
  let open: (Status.Copy) -> Void
  @State private var wrongAccount = false

  private var name: String { "Claude \(current.copy.name)" }

  var body: some View {
    GroupBox {
      VStack(alignment: .leading, spacing: 10) {
        HStack(alignment: .firstTextBaseline) {
          Text("Finish setting up \(name)").font(.headline)
          Spacer()
          Button("Not Now") { guide.hide() }.help("Hides these steps. The list keeps a link to them.")
        }
        // With the link router on, there may be nothing to quit
        if current.step == .quitOthers || current.others.isEmpty {
          row(.quitOthers, "Quit your other Claudes") {
            Text("Still open: \(current.others.formatted(.list(type: .and))). Quit each one with Cmd+Q, "
              + "or the sign-in could end up there. Closing its window isn't enough.")
          }
        }
        row(.open, "Open \(name)") {
          Button("Open \(name)") { open(current.copy) }.keyboardShortcut(.defaultAction)
        }
        row(.signIn, "Sign in with the account you want there") {
          Text("Your browser suggests the account that is signed in to claude.ai. To use another one, switch there first. \(linkAdvice)")
          Button("I've Signed In") { guide.saysSignedIn() }
            .help("SecundOh normally notices by itself. Use this if it doesn't.")
        }
        row(.checkAccount, "Check that it's the right account") {
          Text("In \(name), open the account menu and look at the email address.")
          HStack {
            Button("It's the Right One") { guide.confirm() }
            Button("It's Another Account") { wrongAccount = true }
          }
          if wrongAccount {
            Text("Sign out in \(name). In your browser, sign out of claude.ai or switch to the right account. "
              + "Then sign in again in \(name), and check the email address once more.")
          }
        }
      }
      .padding(6)
      .frame(maxWidth: .infinity, alignment: .leading)
    }
    .onChange(of: current.copy.data) { wrongAccount = false }
  }

  private var linkAdvice: String {
    switch current.links {
    case .arrive: ""
    case .choose: "If you're asked which Claude the sign-in is for, choose \(name)."
    case .stay: "Don't switch to another Claude until you're signed in."
    }
  }

  /// A step: ticked, current with what to do, or still to come
  @ViewBuilder private func row(_ step: SignInGuide.Step, _ title: String, @ViewBuilder now: () -> some View) -> some View {
    let isDone = step.rawValue < current.step.rawValue, isNow = step == current.step
    HStack(alignment: .firstTextBaseline, spacing: 8) {
      Image(systemName: isDone ? "checkmark.circle.fill" : isNow ? "arrow.right.circle.fill" : "circle")
        .foregroundStyle(isDone ? AnyShapeStyle(.green) : isNow ? AnyShapeStyle(.tint) : AnyShapeStyle(.secondary))
        .accessibilityLabel(isDone ? "Done" : isNow ? "Now" : "Later")
      VStack(alignment: .leading, spacing: 6) {
        Text(title).fontWeight(isNow ? .semibold : .regular).foregroundStyle(isNow ? .primary : .secondary)
        if isNow { now().font(.callout) }
      }
      .fixedSize(horizontal: false, vertical: true)
    }
  }
}

/// After the last step
struct FinishedView: View {
  let copy: Status.Copy
  let openMain: () -> Void
  let dismiss: () -> Void

  var body: some View {
    GroupBox {
      VStack(alignment: .leading, spacing: 8) {
        Label("Claude \(copy.name) is ready", systemImage: "checkmark.circle").font(.headline)
        Text("You can use all your Claudes at the same time now. To keep this one in the Dock, click Show Its App in Finder, then drag it to the Dock.")
          .font(.callout).fixedSize(horizontal: false, vertical: true)
        HStack {
          Button("Open the Main Claude", action: openMain)
          Button("Show Its App in Finder") { NSWorkspace.shared.activateFileViewerSelecting([URL(filePath: copy.app)]) }
          Spacer()
          Button("Done", action: dismiss).keyboardShortcut(.defaultAction)
        }
      }
      .padding(6)
      .frame(maxWidth: .infinity, alignment: .leading)
    }
  }
}
