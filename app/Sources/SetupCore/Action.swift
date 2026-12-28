import Foundation

/// A change the user can ask for. Each is one run of one script, which checks everything again itself (D34).
public enum Action: Equatable, Sendable {
  case add(name: String, badge: String, color: String, options: AddOptions = AddOptions())
  case edit(Status.Copy, CopySettings)
  case remove(name: String, delete: DeleteData? = nil)
  /// All that need it, at once
  case update

  public var name: String {
    switch self {
    case .add(let name, _, _, _), .remove(let name, _): name
    case .edit(let copy, _): copy.name
    case .update: ""
    }
  }

  // -- comes before the name, so that no name can be taken for an option
  public var call: ScriptCall {
    switch self {
    case .add(let name, let badge, let color, let options):
      // The app doesn't know the PATH of the user's Terminal
      ScriptCall("install.sh", ["--no-path-check", "--badge", badge, "--color", color] + options.arguments + ["--", name])
    case .edit(let copy, let new):
      ScriptCall("install.sh", ["--no-path-check"] + new.options(changedFrom: CopySettings(of: copy)) + ["--", copy.name])
    case .remove(let name, nil):
      ScriptCall("uninstall.sh", ["--", name])
    case .remove(let name, let delete?):
      // What was typed goes as it is: the script compares it with the name itself (D40)
      ScriptCall("uninstall.sh", ["--delete-data", "--data", delete.folder, "--typed-name", delete.typed, "--", name])
    case .update: ScriptCall("update.sh")
    }
  }

  /// False for what is never started: a deletion whose name wasn't typed exactly, adding a name that is taken (that
  /// would change the copy that has it), an edit that changes nothing, and an update that nothing needs
  func canStart(with status: Status) -> Bool {
    switch self {
    case .add(let name, _, _, _): !status.isTaken(name)
    case .edit(let copy, let new):
      copy.canEdit && new != CopySettings(of: copy)
        // Open on its old folder, it could be opened again on the new one (D58)
        && (new.folder == nil || status.copies.first { $0.app == copy.app }?.running == .no)
    case .remove(_, nil): true
    case .remove(let name, let delete?): delete.confirms(name)
    case .update: !status.toUpdate.isEmpty
    }
  }
}

/// What the badge is drawn on (D55)
public enum BaseIcon: Equatable, Sendable {
  /// Claude's icon as macOS shows it now
  case claude
  /// The one in Claude's own file, white on orange
  case orange
  /// The path of a picture
  case picture(String)

  var arguments: [String] {
    switch self {
    case .claude: ["--base", "claude"]
    case .orange: ["--base", "orange"]
    case .picture(let path): ["--picture", path]
    }
  }
}

/// "More options" of a new copy (D51), and its base icon. What is left as usual isn't passed.
public struct AddOptions: Equatable, Sendable {
  public var icon, command: Bool
  public var base: BaseIcon
  /// nil for the usual one, which install.sh picks from the name
  public var folder: String?
  /// Start with a copy of the main Claude's instructions and skills (D65)
  public var copiesSetup = false
  /// The folder with files in it that the user agreed to use. Set only by a FolderQuestion.
  fileprivate(set) var acceptedFolder: String?

  public init(icon: Bool = true, base: BaseIcon = .claude, command: Bool = true, folder: String? = nil) {
    self.icon = icon
    self.base = base
    self.command = command
    self.folder = folder
  }

  var arguments: [String] {
    var arguments: [String] = base == .claude ? [] : base.arguments
    if !icon { arguments.append("--no-icon") }
    if !command { arguments.append("--no-command") }
    if copiesSetup { arguments.append("--copy-setup") }
    if let folder { arguments += ["--data", folder] }
    if let acceptedFolder { arguments += ["--accept-files-in", acceptedFolder] }
    return arguments
  }
}

/// Whether to use a data folder that already has files, which install.sh refuses until it is named again (D39)
public struct FolderQuestion: Equatable, Sendable {
  /// As install.sh gave it
  public let folder: String
  /// The same change, with the user's yes for that folder only
  public let accepted: Action

  init?(_ action: Action, code: Int32, errors: String) {
    let said = " already has files in it."
    guard code == 11, let line = errors.split(separator: "\n").last(where: { $0.hasPrefix("/") && $0.contains(said) }),
          let end = line.range(of: said, options: .backwards) else { return nil }
    folder = String(line[..<end.lowerBound])
    switch action {
    case .add(let name, let badge, let color, var options):
      options.acceptedFolder = folder
      accepted = .add(name: name, badge: badge, color: color, options: options)
    case .edit(let copy, var new):
      new.acceptedFolder = folder
      accepted = .edit(copy, new)
    case .remove, .update: return nil
    }
  }
}

/// What can be changed once a copy is made. Its name can't: it names the app and its folder.
public struct CopySettings: Equatable, Sendable {
  public var badge, color: String
  public var base: BaseIcon
  public var icon, command: Bool
  /// Another data folder, or nil to keep the one it has (D58)
  public var folder: String?
  fileprivate(set) var acceptedFolder: String?

  public init(badge: String, color: String, base: BaseIcon = .claude, icon: Bool, command: Bool) {
    self.badge = badge
    self.color = color
    self.base = base
    self.icon = icon
    self.command = command
  }

  public init(of copy: Status.Copy) {
    self.init(badge: copy.badge, color: copy.color, base: copy.base, icon: copy.icon, command: copy.command)
  }

  // install.sh keeps what isn't given (D14)
  func options(changedFrom old: CopySettings) -> [String] {
    var options: [String] = []
    if badge != old.badge { options += ["--badge", badge] }
    if color != old.color { options += ["--color", color] }
    if base != old.base { options += base.arguments }
    if icon != old.icon { options.append(icon ? "--icon" : "--no-icon") }
    if command != old.command { options.append(command ? "--command" : "--no-command") }
    if let folder { options += ["--data", folder] }
    if let acceptedFolder { options += ["--accept-files-in", acceptedFolder] }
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
    case .quitCopy: "Quit Claude \(name) yourself, then try again. SecundOh never quits Claude."
    case .confirmFolder: "Its folder already has files. Choose another name or data folder."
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
  /// Set when a copy wasn't added because its folder has files: nothing was changed, and the user can agree to use it
  public let question: FolderQuestion?

  /// `folder`: the copy's data folder, as status.sh gave it before the change
  init(_ action: Action, _ result: ScriptResult, folder: String?) {
    self.action = action
    succeeded = result.code == 0
    next = NextStep(code: result.code)
    question = FolderQuestion(action, code: result.code, errors: result.errors)
    let said = [result.errors, result.output].map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
    message = ForWindow.words(said.filter { !$0.isEmpty }.joined(separator: "\n"))
    if succeeded, let folder, case .remove(let name, nil) = action { keptData = KeptData(name: name, folder: folder) }
  }

  init(_ action: Action, couldNotRun error: any Error) {
    self.action = action
    succeeded = false
    next = .none
    question = nil
    message = "The script couldn't run: \(error.localizedDescription)"
  }
}
