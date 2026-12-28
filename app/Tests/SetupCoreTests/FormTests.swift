import Foundation
import Testing
@testable import SetupCore

@Test func A57_the_form_knows_which_names_and_badges_can_be_used() {
  for name in ["Work", "a", "2", String(repeating: "a", count: 30)] { #expect(Allowed.name(name), "\(name)") }
  for name in ["", "Side Project", "a-b", "Zo\u{eb}", " Work", "Work\n", String(repeating: "a", count: 31)] { #expect(!Allowed.name(name), "\(name)") }
  for badge in ["W", "C2", "WWW"] { #expect(Allowed.badge(badge), "\(badge)") }
  for badge in ["", "WWWW", "a!", "\u{e9}", " "] { #expect(!Allowed.badge(badge), "\(badge)") }
}

private func copy(_ name: String, badge: String, color: String) -> String {
  Sample.copy(name).replacingOccurrences(of: "\"badge\":\"C2\"", with: "\"badge\":\"\(badge)\"")
    .replacingOccurrences(of: "#009E94", with: color)
}

@Test func A58_a_new_one_is_offered_a_badge_and_color_of_its_own() throws {
  func status(_ copies: [String]) throws -> Status { try Status(json: Data(Sample.status(copies: copies).utf8)) }
  let none = try status([])
  #expect(none.newBadge(for: "Work") == "W" && none.newBadge(for: "play") == "P" && none.newColor == "#009E94")
  #expect(none.newBadge(for: "") == "C2")

  let one = try status([copy("Work", badge: "W", color: "#009e94")])
  #expect(one.newColor != none.newColor)
  #expect(one.newBadge(for: "Write") == "WR")
  #expect(one.newBadge(for: "W") == "C2")
  let two = try status([copy("Work", badge: "w", color: "#009E94"), copy("Write", badge: "WR", color: one.newColor)])
  #expect(![none.newColor, one.newColor].contains(two.newColor))
  #expect(two.newBadge(for: "Wrap") == "C2")

  // whatever is there, what is offered can be used
  var copies: [String] = []
  for i in 1...12 {
    let now = try status(copies)
    #expect(Allowed.badge(now.newBadge(for: "Work")) && now.newColor.count == 7)
    copies.append(copy("Work\(i)", badge: now.newBadge(for: "Work"), color: now.newColor))
  }
}

@MainActor @Test func A59_update_runs_the_script_only_when_something_needs_it() async throws {
  let box = try Sandbox()
  try box.standInStatus(Sample.status(copies: [Sample.copy(), Sample.copy("Play", update: "newer")]))
  try box.script("update.sh", "print -r -- \"update $*\" >> '\(box.folder.path)/calls'; print Updated: Claude Work.")
  let m = SetupModel(runner: box.runner)
  await m.refresh()
  #expect(m.status?.toUpdate.isEmpty == true)
  #expect(await !m.perform(.update))

  try box.standInStatus(Sample.status(copies: [Sample.copy(update: "available"), Sample.copy("Play")]))
  await m.refresh()
  #expect(m.status?.toUpdate == ["Claude Work"])
  #expect(await m.perform(.update))
  #expect(m.report?.succeeded == true && m.report?.message.contains("Claude Work") == true)
  #expect(box.calls.filter { $0 != "status" } == ["update "])
}

@Test func A60_the_window_shows_no_terminal_commands() throws {
  let kept = """
    Removed /x/Claude Work.app.
    Its data is kept in /x/work. To delete it, run:
      /x/scripts/uninstall.sh --delete-data Work
    """
  #expect(ForWindow.words(kept) == "Removed /x/Claude Work.app.\nIts data is kept in /x/work.")
  for said in ["The badge must be 1 to 3 letters or digits: a! (see --help).", "Could not draw the icon. Try again, or use --no-icon.",
               "It keeps trying: check with ./router.sh status."] {
    let words = ForWindow.words(said)
    #expect(!words.contains("--") && !words.contains("./") && words.hasSuffix("."), "\(words)")
  }
  #expect(ForWindow.words("Quit Claude Work, then try again.") == "Quit Claude Work, then try again.")
}

@MainActor @Test func A75_the_main_claudes_setup_can_be_copied() async throws {
  func status(_ field: String) throws -> Status {
    try Status(json: Data(Sample.status().replacingOccurrences(of: "\"claude\":{", with: "\"claude\":{\(field)").utf8))
  }
  #expect(try !status("").claude.hasSetup)    // status.sh of an earlier version
  #expect(try !status("\"setup\":false,").claude.hasSetup)
  #expect(try status("\"setup\":true,").claude.hasSetup)

  func call(_ options: AddOptions) -> [String] { Action.add(name: "Work", badge: "W", color: "#009E94", options: options).call.arguments }
  var options = AddOptions()
  #expect(!options.copiesSetup && !call(options).contains("--copy-setup"))
  options.copiesSetup = true
  #expect(call(options).filter { $0 == "--copy-setup" }.count == 1 && call(options).suffix(2) == ["--", "Work"])

  // the folder has files: the user's yes keeps the choice
  let box = try Sandbox()
  try box.standInStatus()
  try box.script("install.sh", "print -u2 '/x/data already has files in it. To use it anyway, confirm.'; exit 11")
  let model = SetupModel(runner: box.runner)
  await model.refresh()
  await model.perform(.add(name: "Work", badge: "W", color: "#009E94", options: options))
  let again = try #require(model.report?.question).accepted.call.arguments
  #expect(again.contains("--copy-setup") && again.contains("--accept-files-in"))
}
