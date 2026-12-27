import Foundation

/// A change the user can ask for. Each is one run of one script, which checks everything again itself (D34).
public enum Action: Equatable, Sendable {
  case add(name: String, badge: String, color: String)
  case edit(Status.Copy, CopySettings)
  case remove(name: String, delete: DeleteData? = nil)

  public var name: String {
    switch self {
    case .add(let name, _, _), .remove(let name, _): name
    case .edit(let copy, _): copy.name
    }
  }

  // -- comes before the name, so that no name can be taken for an option
  public var call: ScriptCall {
    switch self {
    case .add(let name, let badge, let color):
      // The app doesn't know the PATH of the user's Terminal
      ScriptCall("install.sh", ["--no-path-check", "--badge", badge, "--color", color, "--", name])
    case .edit(let copy, let new):
      ScriptCall("install.sh", ["--no-path-check"] + new.options(changedFrom: CopySettings(of: copy)) + ["--", copy.name])
    case .remove(let name, nil):
      ScriptCall("uninstall.sh", ["--", name])
    case .remove(let name, let delete?):
      // What was typed goes as it is: the script compares it with the name itself (D40)
      ScriptCall("uninstall.sh", ["--delete-data", "--data", delete.folder, "--typed-name", delete.typed, "--", name])
    }
  }

  /// False for what is never started: a deletion whose name wasn't typed exactly, adding a name that is taken (that
  /// would change the copy that has it), and an edit that changes nothing
  func canStart(with status: Status) -> Bool {
    switch self {
    case .add(let name, _, _): !status.isTaken(name)
    case .edit(let copy, let new): copy.canEdit && new != CopySettings(of: copy)
    case .remove(_, nil): true
    case .remove(let name, let delete?): delete.confirms(name)
    }
  }
}

/// What can be changed once a copy is made. Its name can't: it names the app and its folder.
public struct CopySettings: Equatable, Sendable {
  public var badge, color: String
  public var icon, command: Bool

  public init(badge: String, color: String, icon: Bool, command: Bool) {
    self.badge = badge
    self.color = color
    self.icon = icon
    self.command = command
  }

  public init(of copy: Status.Copy) {
    self.init(badge: copy.badge, color: copy.color, icon: copy.icon, command: copy.command)
  }

  // install.sh keeps what isn't given (D14)
  func options(changedFrom old: CopySettings) -> [String] {
    var options: [String] = []
    if badge != old.badge { options += ["--badge", badge] }
    if color != old.color { options += ["--color", color] }
    if icon != old.icon { options.append(icon ? "--icon" : "--no-icon") }
    if command != old.command { options.append(command ? "--command" : "--no-command") }
    return options
  }
}

/// Deleting a copy's data, and what the user typed to confirm it.
public struct DeleteData: Equatable, Sendable {
  public let folder, typed: String

  public init(folder: String, typed: String) {
    self.folder = folder
    self.typed = typed
  }

  public func confirms(_ name: String) -> Bool { typed == name }
}

/// The data that a removed copy left.
public struct KeptData: Equatable, Sendable {
  public let name, folder: String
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
  /// Set after a copy was removed without its data
  public private(set) var keptData: KeptData?

  /// `folder`: the copy's data folder, as status.sh gave it before the change
  init(_ action: Action, _ result: ScriptResult, folder: String?) {
    self.action = action
    succeeded = result.code == 0
    next = NextStep(code: result.code)
    let said = [result.errors, result.output].map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
    message = said.filter { !$0.isEmpty }.joined(separator: "\n")
    if succeeded, let folder, case .remove(let name, nil) = action { keptData = KeptData(name: name, folder: folder) }
  }

  init(_ action: Action, couldNotRun error: any Error) {
    self.action = action
    succeeded = false
    next = .none
    message = "The script couldn't run: \(error.localizedDescription)"
  }
}
