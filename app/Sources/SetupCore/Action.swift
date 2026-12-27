import Foundation

/// A change the user can ask for. Each is one run of one script, which checks everything again itself (D34).
public enum Action: Equatable, Sendable {
  case add(name: String, badge: String, color: String)
  case remove(name: String)

  public var name: String {
    switch self {
    case .add(let name, _, _), .remove(let name): name
    }
  }

  // -- comes before the name, so that no name can be taken for an option
  public var call: ScriptCall {
    switch self {
    case .add(let name, let badge, let color):
      // The app doesn't know the PATH of the user's Terminal
      ScriptCall("install.sh", ["--no-path-check", "--badge", badge, "--color", color, "--", name])
    case .remove(let name):
      ScriptCall("uninstall.sh", ["--", name])
    }
  }
}

/// What the user can do about a failure, from the script's exit code (docs/design.md, D36).
public enum NextStep: Sendable {
  case none, fixInput, quitCopy, confirmFolder, installClaude, chooseAnotherName, tryAgain, giveLinksBack

  init(code: Int32) {
    self = switch code {
    case 2: .fixInput
    case 10: .quitCopy
    case 11: .confirmFolder
    case 12: .installClaude
    case 13: .chooseAnotherName
    case 14: .tryAgain
    case 15: .giveLinksBack
    default: .none
    }
  }

  public func advice(for name: String) -> String {
    switch self {
    case .none: ""
    case .fixInput: "Change what you entered, then try again."
    case .quitCopy: "Quit Claude \(name) yourself, then try again. Secundau never quits Claude."
    case .confirmFolder: "Its folder already has files. This trial can't use it: choose another name."
    case .installClaude: "Install Claude in the Applications folder first."
    case .chooseAnotherName: "Choose another name, or rename the app that is there."
    case .tryAgain: "Try again in a moment."
    case .giveLinksBack: "Give the claude:// links back to Claude first."
    }
  }
}

/// How a change went, in the script's own words.
public struct Report: Equatable, Sendable {
  public let action: Action
  public let succeeded: Bool
  public let message: String
  public let next: NextStep

  init(_ action: Action, _ result: ScriptResult) {
    self.action = action
    succeeded = result.code == 0
    next = NextStep(code: result.code)
    let said = [result.errors, result.output].map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
    message = said.filter { !$0.isEmpty }.joined(separator: "\n")
  }

  init(_ action: Action, couldNotRun error: any Error) {
    self.action = action
    succeeded = false
    next = .none
    message = "The script couldn't run: \(error.localizedDescription)"
  }

  /// The command that deletes a removed copy's data, as uninstall.sh printed it. The app never runs it (D40).
  public var deleteCommand: String? {
    let lines = message.components(separatedBy: "\n")
    guard case .remove = action, succeeded, let i = lines.firstIndex(where: { $0.hasSuffix("To delete it, run:") }),
          i + 1 < lines.count else { return nil }
    return lines[i + 1].trimmingCharacters(in: .whitespaces)
  }
}
