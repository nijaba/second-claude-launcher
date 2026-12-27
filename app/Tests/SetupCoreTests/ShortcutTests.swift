import Foundation
import Testing
@testable import SetupCore

private func status(claude: Bool = true, _ names: [String]) throws -> Status {
  try Status(json: Data(Sample.status(claude: claude, copies: names.map { Sample.copy($0) }).utf8))
}

@Test func A66_the_shortcuts_follow_the_list() throws {
  let two = try status(["Play", "Work"])
  #expect(Shortcuts.count(two) == 3)
  #expect((1...3).map { Shortcuts.name(of: $0, in: two) } == ["Claude", "Claude Play", "Claude Work"])
  #expect(Shortcuts.words(for: 2) == "⌃⌥⌘2")
  // the keys go up to 9, and there is nothing to open without Claude
  #expect(try Shortcuts.count(status((1...12).map { "C\($0)" })) == 9)
  #expect(try Shortcuts.count(status(claude: false, ["Work"])) == 0)
}

@Test func A67_a_shortcut_shows_the_one_that_runs_or_opens_it() throws {
  let now = try status(["Work", "Work2"]), work = now.copies[0], other = now.copies[1]
  func runs(_ pid: Int, _ folder: String) -> RunningClaude { RunningClaude(pid: pid, name: "x", folder: folder) }
  let main = runs(1, now.claude.data)
  #expect(Shortcuts.act(1, in: now, running: [runs(2, work.data + "/desktop"), main]) == .show(1))
  #expect(Shortcuts.act(1, in: now, running: [runs(2, work.data + "/desktop")]) == .openMain)
  #expect(Shortcuts.act(2, in: now, running: [main, runs(2, work.data + "/desktop")]) == .show(2))
  #expect(Shortcuts.act(2, in: now, running: [main]) == .open(work.app))
  // one that isn't listed never stands for one that is
  #expect(Shortcuts.act(3, in: now, running: [main, runs(2, work.data + "/desktop"), runs(4, other.data + "more/desktop")]) == .open(other.app))
  #expect(Shortcuts.act(4, in: now, running: [main]) == nil && Shortcuts.act(0, in: now, running: []) == nil)
}

@MainActor @Test func A68_the_shortcuts_are_a_switch() async throws {
  let box = try Sandbox()
  let plain = Sample.status(copies: [Sample.copy()])
  func with(_ more: String) -> String { plain.prefix(upTo: plain.lastIndex(of: "}")!) + "," + more + "}" }
  #expect(try !Status(json: Data(plain.utf8)).hasShortcuts)
  try box.standInStatus(with("\"shortcuts\":true,\"borders\":{\"on\":false,\"running\":false,\"windOh\":true}"))
  try box.script("shortcuts.sh", "print -r -- \"shortcuts $*\" >> '\(box.folder.path)/calls'; [[ $1 == on ]] || { print -u2 no; exit 1 }")
  let model = SetupModel(runner: box.runner)
  await model.refresh()
  #expect(model.status?.hasShortcuts == true)
  #expect(!model.shortcutsNeedQuestion)    // they are on already
  #expect(await model.setShortcuts(true) == nil)
  #expect(await model.setShortcuts(false)?.hasPrefix("no") == true)
  #expect(box.calls.filter { $0.hasPrefix("shortcuts") } == ["shortcuts on", "shortcuts off"])
  try box.standInStatus(with("\"shortcuts\":false,\"borders\":{\"on\":false,\"running\":false,\"windOh\":true}"))
  await model.refresh()
  #expect(model.shortcutsNeedQuestion)
  let item = try PropertyListSerialization.data(fromPropertyList: ["ProgramArguments": ["x", "--background", "shortcuts"]], format: .xml, options: 0)
  let settings = BackgroundSettings(loginItem: item)
  #expect(settings.shortcuts && settings.anything && !settings.borders)
}
