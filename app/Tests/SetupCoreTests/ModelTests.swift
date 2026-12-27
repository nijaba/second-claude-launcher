import Foundation
import Testing
@testable import SetupCore

// What the window shows and offers. Names start with an ID of docs/app-test-plan.md.

@MainActor private func model(_ box: Sandbox) -> SetupModel { SetupModel(runner: box.runner) }

@MainActor private func until(_ done: () -> Bool) async throws {
  for _ in 0..<500 where !done() { try await Task.sleep(for: .milliseconds(10)) }
  #expect(done())
}

@MainActor @Test(.timeLimit(.minutes(1))) func A5_one_change_at_a_time_and_quitting_waits() async throws {
  let box = try Sandbox()
  try box.standInStatus()
  // it runs until the file go is there
  try box.script("install.sh", """
    print -r -- install >> '\(box.folder.path)/calls'
    until [[ -e '\(box.folder.path)/go' ]]; do sleep 0.02; done
    print -r -- finished >> '\(box.folder.path)/calls'
    """)
  try box.script("uninstall.sh", "print -r -- uninstall >> '\(box.folder.path)/calls'")
  let m = model(box)
  await m.refresh()
  #expect(m.canChange)

  let first = Task { await m.perform(.add(name: "Work", badge: "C2", color: "#009E94")) }
  try await until { box.calls.contains("install") }
  #expect(m.busy && !m.canChange)
  #expect(await m.perform(.remove(name: "Work")) == false)

  var idle = false
  let waiting = Task { await m.whenIdle(); idle = true }
  try await Task.sleep(for: .milliseconds(100))
  #expect(!idle)
  try box.write("", to: "go")
  #expect(await first.value)
  await waiting.value
  #expect(idle && !m.busy && m.canChange)
  #expect(box.calls.contains("finished") && !box.calls.contains("uninstall"))
  await m.whenIdle()    // nothing runs: at once
}

@Test func A6_the_answer_is_read() throws {
  let none = try Status(json: Data(Sample.status().utf8))
  #expect(none.copies.isEmpty && none.claude.installed && !none.router.installed && none.version == "0.5.0")

  let two = try Status(json: Data(Sample.status(
    claude: false, copies: [Sample.copy("Play", running: "yes", update: "newer"), Sample.copy(running: "unknown", update: "available", version: "")],
    router: Sample.router(installed: true, links: "other", app: "com.example.other", choices: "[\"Claude\",\"Claude Work\"]")).utf8))
  #expect(!two.claude.installed)
  #expect(two.copies.map(\.name) == ["Play", "Work"])
  #expect(two.copies.map(\.running) == [.yes, .unknown])
  #expect(two.copies.map(\.update) == [.newer, .available])
  #expect(two.router.links == .other && two.router.linksApp == "com.example.other")
  #expect(two.router.signInChoices == ["Claude", "Claude Work"])
  for links in ["router", "claude", "none", "unknown"] {
    #expect(try Status(json: Data(Sample.status(router: Sample.router(links: links)).utf8)).router.links.rawValue == links)
  }
}

@MainActor @Test func A6_an_answer_that_cannot_be_read_offers_no_change() async throws {
  let box = try Sandbox()
  let m = model(box)
  #expect(!m.canChange)    // nothing read yet
  for bad in ["", "not json", "{}", Sample.status(format: 2), Sample.status(copies: [Sample.copy(running: "perhaps")])] {
    try box.standInStatus()
    await m.refresh()
    #expect(m.canChange && m.statusProblem == nil)
    try box.standInStatus(bad)
    await m.refresh()
    #expect(m.status == nil && !m.canChange, "\(bad)")
    #expect(m.statusProblem?.isEmpty == false)
  }
  // it fails, or isn't there
  try box.script("status.sh", "print -u2 broken; exit 1")
  await m.refresh()
  #expect(m.statusProblem?.contains("broken") == true && !m.canChange)
  try FileManager.default.removeItem(at: box.scripts.appending(path: "status.sh"))
  await m.refresh()
  #expect(m.statusProblem != nil && !m.canChange)
}

@Test func A7_unknown_is_not_stopped() throws {
  let words = try ["yes", "no", "unknown"].map {
    try Status(json: Data(Sample.status(copies: [Sample.copy(running: $0)]).utf8)).copies[0].stateWords
  }
  #expect(words[0] == "Running" && words[1] == "Not running")
  #expect(!words[2].lowercased().contains("not running") && words[2].contains("ouldn't check"))
}

@MainActor @Test func A8_each_exit_code_gives_the_next_step() async throws {
  let box = try Sandbox()
  try box.standInStatus()
  let m = model(box)
  await m.refresh()
  let expected: [Int32: NextStep] = [
    0: .none, 1: .none, 2: .fixInput, 10: .quitCopy, 11: .confirmFolder, 12: .installClaude, 13: .chooseAnotherName,
    14: .tryAgain, 15: .giveLinksBack, 77: .none,
  ]
  for (code, step) in expected {
    try box.script("uninstall.sh", "print -u2 -r -- 'the reason, \(code)'; exit \(code)")
    await m.perform(.remove(name: "Work"))
    let report = try #require(m.report)
    #expect(report.succeeded == (code == 0), "\(code)")
    #expect(report.next == step, "\(code)")
    #expect(report.message.contains("the reason, \(code)"))
  }
  // the script can't run at all
  try FileManager.default.removeItem(at: box.scripts.appending(path: "uninstall.sh"))
  await m.perform(.remove(name: "Work"))
  #expect(m.report?.succeeded == false)
}

@MainActor @Test func A9_the_state_is_read_again_after_a_change() async throws {
  let box = try Sandbox()
  try box.standInStatus()
  let m = model(box)
  await m.refresh()
  // it says it worked, but no copy is there: none is shown
  try box.script("install.sh", "print Made it.")
  await m.perform(.add(name: "Work", badge: "C2", color: "#009E94"))
  #expect(m.report?.succeeded == true && m.status?.copies.isEmpty == true)
  #expect(box.calls.count == 2)
  // it fails, yet a copy is there: it is shown
  try box.script("install.sh", "exit 1")
  try box.write(Sample.status(copies: [Sample.copy()]), to: "status.json")
  await m.perform(.add(name: "Work", badge: "C2", color: "#009E94"))
  #expect(m.report?.succeeded == false && m.status?.copies.count == 1)
  #expect(box.calls.count == 3)
}

@Test func A13_only_the_exact_name_confirms() {
  #expect(DeleteData(folder: "/x/work", typed: "Work").confirms("Work"))
  for typed in ["", "work", "Work ", " Work", "Wor", "WORK", "Work\n"] {
    #expect(!DeleteData(folder: "/x/work", typed: typed).confirms("Work"), "\(typed)")
  }
}

@Test func A13_what_was_typed_is_passed_unchanged() {
  // without it, nothing about the data is passed
  #expect(Action.add(name: "Work", badge: "C2", color: "#009E94").call.arguments.contains("--delete-data") == false)
  #expect(Action.remove(name: "Work").call == ScriptCall("uninstall.sh", ["--", "Work"]))
  // the script compares it with the name: it must not be tidied up, nor replaced by the name
  for typed in ["Work", "work ", "", "--x"] {
    #expect(Action.remove(name: "Work", delete: DeleteData(folder: "/x/my data", typed: typed)).call
      == ScriptCall("uninstall.sh", ["--delete-data", "--data", "/x/my data", "--typed-name", typed, "--", "Work"]))
  }
}

@MainActor @Test func A13_an_unconfirmed_deletion_does_not_run() async throws {
  let box = try Sandbox()
  try box.standInStatus(Sample.status(copies: [Sample.copy()]))
  try box.script("uninstall.sh", "print -r -- uninstall >> '\(box.folder.path)/calls'")
  let m = model(box)
  await m.refresh()
  #expect(await m.perform(.remove(name: "Work", delete: DeleteData(folder: "/x/work", typed: "work"))) == false)
  #expect(box.calls == ["status"])
}

@MainActor @Test func A13_after_removing_a_copy_its_kept_data_can_be_deleted() async throws {
  let box = try Sandbox()
  try box.standInStatus(Sample.status(copies: [Sample.copy()]))
  try box.script("uninstall.sh", "print Removed it.")
  let m = model(box)
  await m.refresh()
  await m.perform(.remove(name: "Work"))
  // the folder is the one status.sh gave before the copy went
  #expect(m.report?.keptData == KeptData(name: "Work", folder: "/Users/x/.claude-instances/work"))
  // not after a failure, nor once deleted
  try box.script("uninstall.sh", "exit 1")
  await m.perform(.remove(name: "Work"))
  #expect(m.report?.keptData == nil)
  try box.script("uninstall.sh", "print Deleted it.")
  await m.perform(.remove(name: "Work", delete: DeleteData(folder: "/Users/x/.claude-instances/work", typed: "Work")))
  #expect(m.report?.succeeded == true && m.report?.keptData == nil)
}

@MainActor @Test func A14_a_running_copy_is_left_to_the_user() async throws {
  let box = try Sandbox()
  try box.standInStatus(Sample.status(copies: [Sample.copy(running: "yes")]))
  try box.script("uninstall.sh", "print -r -- uninstall >> '\(box.folder.path)/calls'; print -u2 'Claude Work is running.'; exit 10")
  let m = model(box)
  await m.refresh()
  await m.perform(.remove(name: "Work"))
  #expect(m.report?.next == .quitCopy)
  #expect(NextStep.quitCopy.advice(for: "Work").contains("Quit Claude Work"))
  // it ran the script once, and nothing else but the status
  #expect(box.calls == ["status", "uninstall", "status"])
}

@Test func A12_edit_sends_only_what_changed() throws {
  let copy = try Status(json: Data(Sample.status(copies: [Sample.copy()]).utf8)).copies[0]
  let now = CopySettings(of: copy)
  #expect(now == CopySettings(badge: "C2", color: "#009E94", icon: true, command: true))
  func arguments(_ change: (inout CopySettings) -> Void) -> [String] {
    var new = now
    change(&new)
    return Action.edit(copy, new).call.arguments
  }
  #expect(Action.edit(copy, now).call.script == "install.sh")
  #expect(arguments { $0.badge = "W" } == ["--no-path-check", "--badge", "W", "--", "Work"])
  #expect(arguments { $0.color = "#112233" } == ["--no-path-check", "--color", "#112233", "--", "Work"])
  #expect(arguments { $0.icon = false } == ["--no-path-check", "--no-icon", "--", "Work"])
  #expect(arguments { $0.command = false } == ["--no-path-check", "--no-command", "--", "Work"])
  #expect(arguments { $0 = CopySettings(badge: "--x", color: "$(id)", icon: false, command: false) }
    == ["--no-path-check", "--badge", "--x", "--color", "$(id)", "--no-icon", "--no-command", "--", "Work"])
}

@Test func A12_what_was_off_can_be_turned_on() throws {
  let json = Sample.copy().replacingOccurrences(of: "\"icon\":true,\"command\":true", with: "\"icon\":false,\"command\":false")
  let copy = try Status(json: Data(Sample.status(copies: [json]).utf8)).copies[0]
  let on = CopySettings(badge: "C2", color: "#009E94", icon: true, command: true)
  #expect(Action.edit(copy, on).call.arguments == ["--no-path-check", "--icon", "--command", "--", "Work"])
}

@MainActor @Test func A12_nothing_changed_runs_nothing_nor_a_copy_from_a_newer_version() async throws {
  let box = try Sandbox()
  try box.standInStatus(Sample.status(copies: [Sample.copy(), Sample.copy("Play", update: "newer")]))
  try box.script("install.sh", "print -r -- install >> '\(box.folder.path)/calls'")
  let m = model(box)
  await m.refresh()
  let copies = try #require(m.status?.copies)
  #expect(copies[0].canEdit && !copies[1].canEdit)
  var new = CopySettings(of: copies[0])
  #expect(await m.perform(.edit(copies[0], new)) == false)
  new.badge = "W"
  // installing would put an older version over it
  #expect(await m.perform(.edit(copies[1], new)) == false)
  #expect(box.calls == ["status"])
  #expect(await m.perform(.edit(copies[0], new)))
  #expect(box.calls == ["status", "install", "status"])
}

@MainActor @Test func A21_add_refuses_a_name_that_is_listed() async throws {
  let box = try Sandbox()
  try box.standInStatus(Sample.status(copies: [Sample.copy()]))
  try box.script("install.sh", "print -r -- install >> '\(box.folder.path)/calls'")
  let m = model(box)
  await m.refresh()
  for name in ["Work", "work", "WORK"] {
    #expect(m.isTaken(name))
    #expect(await m.perform(.add(name: name, badge: "W", color: "#112233")) == false)
  }
  #expect(!m.isTaken("Work2") && !m.isTaken(""))
  #expect(box.calls == ["status"])
}

@Test func A22_the_size_is_shown_or_unknown() throws {
  func copy(_ json: String) throws -> Status.Copy { try Status(json: Data(Sample.status(copies: [json]).utf8)).copies[0] }
  #expect(try copy(Sample.copy()).dataBytes == nil && copy(Sample.copy()).sizeWords == nil)
  let sized = try copy(Sample.copy().replacingOccurrences(of: "\"dataExists\":true", with: "\"dataExists\":true,\"dataBytes\":11500000000"))
  #expect(sized.dataBytes == 11_500_000_000)
  #expect(sized.sizeWords?.contains("GB") == true && sized.sizeWords?.contains("11") == true)
}

@MainActor @Test func A22_the_sizes_are_asked_for() async throws {
  let box = try Sandbox()
  try box.script("status.sh", "print -r -- \"$*\" > '\(box.folder.path)/calls'")
  await model(box).refresh()
  #expect(box.calls == ["--json --sizes"])
}

@Test func A23_the_usage_page_is_a_fixed_address() {
  #expect(Links.usage.absoluteString == "https://claude.ai/settings/usage")
}

@Test func A24_the_main_claude_is_shown_with_its_state() throws {
  func main(_ state: String) throws -> Status.Claude { try Status(json: Data(Sample.status(main: state).utf8)).claude }
  #expect(try main("yes").running.words == "Running" && main("no").running.words == "Not running")
  #expect(try main("unknown").running.words.contains("ouldn't check"))
  #expect(try main("no").app == "/Applications/Claude.app" && main("no").sizeWords == nil)
}

@MainActor @Test(.timeLimit(.minutes(1))) func A24_open_runs_its_script_once_and_shows_a_failure() async throws {
  let box = try Sandbox()
  try box.standInStatus()
  try box.script("open-main.sh", """
    print -r -- "open $#" >> '\(box.folder.path)/calls'
    until [[ -e '\(box.folder.path)/go' ]]; do sleep 0.02; done
    """)
  let m = model(box)
  await m.refresh()
  let first = Task { await m.openMain() }
  try await until { box.calls.contains("open 0") }
  // a second click meanwhile could start a second one on the same data
  #expect(m.busy)
  #expect(await m.openMain() == nil)
  try box.write("", to: "go")
  #expect(await first.value == nil)
  #expect(box.calls == ["status", "open 0", "status"])

  try box.script("open-main.sh", "print -u2 'the reason'; exit 14")
  #expect(await m.openMain()?.contains("the reason") == true)
  #expect(!m.busy)
}

@Test func A25_every_claude_shows_claudes_version() throws {
  let copies = [Sample.copy("Work"), Sample.copy("Old", update: "available", version: "0.4.0"),
                Sample.copy("Older", update: "available", version: ""), Sample.copy("New", update: "newer", version: "9.0.0")]
  let status = try Status(json: Data(Sample.status(copies: copies).utf8))
  #expect(status.claude.versionWords == "Claude 1.2.3")
  #expect(status.copies[0].updateWords == nil)
  #expect(status.copies[1].updateWords == "Needs an update" && status.copies[2].updateWords == "Needs an update")
  #expect(status.copies[3].updateWords == "Made by a newer SecundOh")
  #expect(try Status(json: Data(Sample.status(claude: false).utf8)).claude.versionWords == "unknown version")
}

@Test func A26_the_footer_names_secundoh_and_links_to_its_repository() throws {
  let status = try Status(json: Data(Sample.status().utf8))
  #expect(Links.nameAndVersion(status) == "SecundOh 0.5.0")
  #expect(Links.nameAndVersion(nil) == "SecundOh")
  #expect(Links.repository.absoluteString == "https://github.com/nijaba/secundoh")
}

@Test func A27_add_sends_only_the_options_that_were_changed() {
  func arguments(_ options: AddOptions) -> [String] {
    Action.add(name: "Work", badge: "W", color: "#112233", options: options).call.arguments
  }
  let usual = ["--no-path-check", "--badge", "W", "--color", "#112233"]
  #expect(arguments(AddOptions()) == usual + ["--", "Work"])
  #expect(arguments(AddOptions(icon: false)) == usual + ["--no-icon", "--", "Work"])
  #expect(arguments(AddOptions(command: false)) == usual + ["--no-command", "--", "Work"])
  #expect(arguments(AddOptions(folder: "/Users/x/my $(id) data")) == usual + ["--data", "/Users/x/my $(id) data", "--", "Work"])
}

@MainActor @Test func A11_a_folder_with_files_is_asked_about_by_name() async throws {
  let box = try Sandbox()
  try box.standInStatus()
  try box.script("install.sh", """
    print -r -- "install $*" >> '\(box.folder.path)/calls'
    [[ " $* " == *" --accept-files-in "* ]] && exit 0
    print -u2 'WARNING: something else'
    print -u2 -r -- "/Users/x/it's mine already has files in it. To use it anyway, run this in Terminal and confirm."
    exit 11
    """)
  let m = model(box)
  await m.refresh()
  let add = Action.add(name: "Work", badge: "W", color: "#112233", options: AddOptions(command: false, folder: "/Users/x/link"))
  await m.perform(add)
  // the folder is the one the script found, not the one that was chosen, which may be a link to it
  let question = try #require(m.report?.question)
  #expect(question.folder == "/Users/x/it's mine")

  // Cancel runs nothing
  m.dismissReport()
  #expect(m.report == nil && box.calls.count == 3)

  await m.perform(question.accepted)
  #expect(m.report?.succeeded == true && m.report?.question == nil)
  #expect(box.calls[3] == "install --no-path-check --badge W --color #112233 --no-command --data /Users/x/link "
    + "--accept-files-in /Users/x/it's mine -- Work")
}

@MainActor @Test func A11_nothing_is_asked_for_another_failure_or_without_a_folder() async throws {
  let box = try Sandbox()
  try box.standInStatus()
  let m = model(box)
  await m.refresh()
  for (body, code) in [("/Users/x/a already has files in it.", 1), ("no folder is named", 11)] {
    try box.script("install.sh", "print -u2 -r -- '\(body)'; exit \(code)")
    await m.perform(.add(name: "Work", badge: "W", color: "#112233"))
    #expect(m.report?.succeeded == false && m.report?.question == nil)
  }
}

@Test func A28_the_privacy_policy_is_a_fixed_address() {
  #expect(Links.privacy.absoluteString == "https://nijalabs.com/privacy/secundoh")
}

@Test func A34_the_base_icon_is_sent_only_when_it_differs() throws {
  func add(_ base: BaseIcon) -> [String] {
    Action.add(name: "Work", badge: "W", color: "#112233", options: AddOptions(base: base)).call.arguments
  }
  let usual = ["--no-path-check", "--badge", "W", "--color", "#112233"]
  #expect(add(.claude) == usual + ["--", "Work"])
  #expect(add(.orange) == usual + ["--base", "orange", "--", "Work"])
  #expect(add(.picture("/Users/x/my $(id).png")) == usual + ["--picture", "/Users/x/my $(id).png", "--", "Work"])

  func copy(_ base: String) throws -> Status.Copy {
    let json = Sample.copy().replacingOccurrences(of: "\"icon\":true", with: "\"icon\":true,\"base\":\"\(base)\"")
    return try Status(json: Data(Sample.status(copies: [json]).utf8)).copies[0]
  }
  func edit(_ copy: Status.Copy, _ base: BaseIcon) -> [String] {
    var new = CopySettings(of: copy)
    new.base = base
    return Action.edit(copy, new).call.arguments
  }
  let orange = try copy("orange"), picture = try copy("picture")
  #expect(edit(orange, .orange) == ["--no-path-check", "--", "Work"])
  #expect(edit(orange, .claude) == ["--no-path-check", "--base", "claude", "--", "Work"])
  #expect(edit(orange, .picture("/p.png")) == ["--no-path-check", "--picture", "/p.png", "--", "Work"])
  let kept = BaseIcon.picture(picture.app + "/Contents/Resources/Base.png")
  #expect(CopySettings(of: picture).base == kept)
  #expect(edit(picture, kept) == ["--no-path-check", "--", "Work"])
  // an answer that doesn't say
  let before = try Status(json: Data(Sample.status(copies: [Sample.copy()]).utf8)).copies[0]
  #expect(CopySettings(of: before).base == .claude)
}

@Test func A36_edit_sends_the_data_folder_only_when_it_changes() throws {
  let copy = try Status(json: Data(Sample.status(copies: [Sample.copy()]).utf8)).copies[0]
  var new = CopySettings(of: copy)
  #expect(new.folder == nil)
  new.folder = "/Users/x/my $(id) data"
  #expect(Action.edit(copy, new).call.arguments == ["--no-path-check", "--data", "/Users/x/my $(id) data", "--", "Work"])
}

@MainActor @Test func A36_the_folder_of_a_running_copy_stays() async throws {
  for running in ["yes", "unknown"] {
    let box = try Sandbox()
    try box.standInStatus(Sample.status(copies: [Sample.copy(running: running)]))
    try box.script("install.sh", "print -r -- install >> '\(box.folder.path)/calls'")
    let m = model(box)
    await m.refresh()
    let copy = try #require(m.status?.copies.first)
    var new = CopySettings(of: copy)
    new.folder = "/Users/x/other"
    #expect(await m.perform(.edit(copy, new)) == false)
    new.folder = nil
    new.badge = "W"
    #expect(await m.perform(.edit(copy, new)))
  }
}

@Test func A37_the_reminder_names_who_must_be_reopened() throws {
  func reminder(main: Bool, copies: [(String, Bool)]) throws -> Reminder? {
    let list = copies.map { name, old in
      Sample.copy(name, running: "yes").replacingOccurrences(of: "\"running\"", with: "\"reopen\":\(old),\"running\"") }
    let json = Sample.status(copies: list).replacingOccurrences(of: "\"installed\":true,\"version\"", with: "\"installed\":true,\"reopen\":\(main),\"version\"")
    return Reminder(try Status(json: Data(json.utf8)))
  }
  #expect(try reminder(main: false, copies: [("Work", false)]) == nil)
  let one = try #require(try reminder(main: false, copies: [("Work", true), ("Play", false)]))
  #expect(one.body.contains("Claude Work") && !one.body.contains("Play"))
  let all = try #require(try reminder(main: true, copies: [("Work", true), ("Play", true)]))
  #expect(all.body.contains("Claude, Claude Work and Claude Play") || all.body.contains("Claude, Claude Work, and Claude Play"))
  #expect(one.id != all.id)
}

@Test func A37_once_per_update() throws {
  let memory = try #require(UserDefaults(suiteName: "secundoh-test-\(UUID().uuidString)"))
  #expect(Reminder.isNew("1.2.3 Work", memory: memory))
  Reminder.remember("1.2.3 Work", memory: memory)
  #expect(!Reminder.isNew("1.2.3 Work", memory: memory))
  #expect(Reminder.isNew("1.2.4 Work", memory: memory))
}

@MainActor @Test func A37_the_switch_runs_the_script_and_shows_what_it_did() async throws {
  let box = try Sandbox()
  try box.standInStatus()
  try box.script("reminder.sh", "print -r -- \"reminder $*\" >> '\(box.folder.path)/calls'; [[ $1 == on ]] || { print -u2 no; exit 1 }")
  let m = model(box)
  await m.refresh()
  #expect(m.status?.remindsAfterUpdates == false)
  #expect(await m.remind(true, app: "/Users/x/Applications/SecundOh.app") == nil)
  #expect(await m.remind(false, app: "/x")?.contains("no") == true)
  #expect(box.calls == ["status", "reminder on /Users/x/Applications/SecundOh.app", "status", "reminder off", "status"])
}
