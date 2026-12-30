import SetupCore
import SwiftUI

/// An update of Claude that waits, or second Claudes that closed meanwhile (docs/design.md, D64)
struct ClaudeUpdateView: View {
  let update: ClaudeUpdate
  let canChange: Bool

  static func isNeeded(_ update: ClaudeUpdate) -> Bool { update.waiting != nil || !update.closed.isEmpty }

  var body: some View {
    VStack(alignment: .leading, spacing: 6) {
      HStack {
        Label(title, systemImage: "arrow.triangle.2.circlepath").font(.headline)
        if update.closed.isEmpty { Spacer(); updateButton }
      }
      if !update.closed.isEmpty {
        HStack {
          Button("Reopen") { Task { await update.reopenClosed() } }.disabled(!canChange).accessibilityLabel("Reopen \(closed)")
          Button("Leave It Closed") { update.leaveClosed() }.accessibilityLabel("Leave \(closed) closed")
          Spacer()
          updateButton
        }
      }
    }
    .padding(6)
  }

  @ViewBuilder private var updateButton: some View {
    if update.waiting != nil { Button("Update Claude…") { update.begin() }.disabled(!canChange) }
  }

  private var closed: String { update.closed.map(\.words).formatted(.list(type: .and)) }

  private var title: String {
    guard !update.closed.isEmpty else { return "Claude \(update.waiting ?? "") is ready to install" }
    return update.waiting != nil ? "\(closed) closed while a Claude update was waiting" : "Claude was updated: \(closed) had closed before"
  }

}

/// The Claudes to quit. The user does it: SecundOh never quits a Claude (D41).
struct ClaudeUpdateSheet: View {
  let update: ClaudeUpdate

  var body: some View {
    VStack(alignment: .leading, spacing: 14) {
      Text("Update Claude").font(.title2).bold().accessibilityAddTraits(.isHeader)
      Text("It can't be installed while any Claude is open. Quit these when you're ready, with Cmd+Q: closing a window isn't enough. Anything they are doing stops, Claude Code sessions included. "
        + "SecundOh opens them again once the update is in.")
        .fixedSize(horizontal: false, vertical: true)
      VStack(alignment: .leading, spacing: 8) {
        ForEach(update.noted) { one in
          HStack {
            Image(systemName: one.isOpen ? "circle" : "checkmark.circle.fill").foregroundStyle(one.isOpen ? .secondary : Color.accentColor)
            Text(one.words)
            Spacer()
            Text(one.isOpen ? "Open" : "Quit").foregroundStyle(.secondary)
          }
          .accessibilityElement(children: .combine)
        }
      }
      HStack {
        if update.phase != .quitting {
          ProgressView().controlSize(.small).accessibilityHidden(true)
          Text(update.phase == .opening ? "Opening them again…" : "Claude's installer is working…").foregroundStyle(.secondary)
        }
        Spacer()
        Button("Cancel", role: .cancel) { update.cancel() }.keyboardShortcut(.cancelAction).disabled(update.phase == .opening)
      }
    }
    .padding(20)
    .frame(width: 420)
    .interactiveDismissDisabled()
  }
}
