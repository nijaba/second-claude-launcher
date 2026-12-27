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
