import Foundation
import Testing
@testable import SetupCore

private func item(_ arguments: [String]) throws -> Data {
  try PropertyListSerialization.data(fromPropertyList: ["Label": "x", "ProgramArguments": arguments], format: .xml, options: 0)
}

@Test func A54_what_is_on_comes_from_the_login_item() throws {
  let program = "/Users/x/Applications/SecundOh.app/Contents/MacOS/SecundOh"
  let all = BackgroundSettings(loginItem: try item([program, "--background", "borders", "links", "reminder", "sign-in=Claude Work"]))
  #expect(all.borders && all.links && all.notifications && all.signIn == "Claude Work" && all.anything)
  let one = BackgroundSettings(loginItem: try item([program, "--background", "links", "something-new"]))
  #expect(!one.borders && one.links && !one.notifications && one.signIn == "ask")
  // none, one that isn't ours, or a damaged one: nothing is on
  for data in [nil, try item(["/bin/ls", "borders"]), try item([]), Data("junk".utf8)] {
    #expect(!BackgroundSettings(loginItem: data).anything)
  }
}

@Test func A55_a_notice_for_each_thing_to_do() throws {
  func notices(_ copies: [String] = [], router: String = Sample.router()) throws -> [Notice] {
    Notice.all(try Status(json: Data(Sample.status(copies: copies, router: router).utf8)))
  }
  #expect(try notices([Sample.copy()], router: Sample.router(installed: true, links: "router")).isEmpty)
  let update = try notices([Sample.copy(update: "available", version: "0.4.0"), Sample.copy("Play")])
  #expect(update.map(\.kind) == [.update] && update[0].body.contains("Claude Work") && !update[0].body.contains("Play"))
  let taken = try notices(router: Sample.router(installed: true, links: "other", app: "com.example.other"))
  #expect(taken.map(\.kind) == [.links] && taken[0].body.contains("com.example.other"))
  // it says how to get them back, and gives the app's name if it is known
  let named = Notice.all(try Status(json: Data(Sample.status(router: Sample.router(installed: true, links: "other", app: "com.example.other")).utf8))) { _ in "Other" }
  #expect(named[0].body.contains("Other") && !named[0].body.contains("com.example") && named[0].body.contains("reopen Claude"))
  #expect(named[0].id == taken[0].id)
  // the links are none of its business when it doesn't route them
  #expect(try notices(router: Sample.router(links: "other", app: "com.example.other")).isEmpty)
}

@Test func A55_once_until_it_is_done() throws {
  let memory = try #require(UserDefaults(suiteName: "secundoh-test-\(UUID().uuidString)"))
  let a = Notice(kind: .update, title: "t", body: "b", id: "1"), b = Notice(kind: .update, title: "t", body: "b", id: "2")
  #expect(Notice.new([a], memory: memory) == [a])
  a.remember(memory: memory)
  #expect(Notice.new([a], memory: memory).isEmpty)
  #expect(Notice.new([b], memory: memory) == [b])
  // done, then needed again
  #expect(Notice.new([], memory: memory).isEmpty)
  #expect(Notice.new([a], memory: memory) == [a])
}

private func status(links: Bool, linksGoTo: String = "router", app: String = "", reminder: Bool = false) -> String {
  let s = Sample.status(router: Sample.router(installed: links, links: linksGoTo, app: app, choices: "[\"Claude\",\"Claude Work\"]"))
  return s.prefix(upTo: s.lastIndex(of: "}")!) + ",\"reminder\":\(reminder)}"
}

@MainActor @Test func A15_the_switch_for_the_links() async throws {
  let box = try Sandbox()
  try box.standInStatus(status(links: false, linksGoTo: "claude"))
  try box.script("router.sh", "print -r -- \"router $*\" >> '\(box.folder.path)/calls'")
  let m = SetupModel(runner: box.runner)
  await m.refresh()
  #expect(m.status?.router.canTurnOn == true)
  #expect(await m.setLinks(true) == nil)
  #expect(await m.setLinks(false) == nil)
  #expect(await m.setSignIn("Claude Work") == nil)
  #expect(box.calls.filter { $0 != "status" } == ["router install", "router uninstall", "router sign-in Claude Work"])

  // another app has the links: it can only be turned off
  try box.standInStatus(status(links: false, linksGoTo: "other", app: "com.example.other"))
  await m.refresh()
  #expect(m.status?.router.canTurnOn == false)

  // who can get sign-in links: the settings, then the copies that status.sh gives; one that isn't there any more stays shown
  try box.standInStatus(status(links: true))
  await m.refresh()
  #expect(m.status?.router.signInOptions == ["ask", "last", "Claude", "Claude Work"])
  try box.standInStatus(status(links: true).replacingOccurrences(of: "\"signIn\":\"ask\"", with: "\"signIn\":\"Claude Old\""))
  await m.refresh()
  #expect(m.status?.router.signInOptions == ["ask", "last", "Claude", "Claude Work", "Claude Old"])
}

@MainActor @Test func A56_the_switch_for_the_notifications() async throws {
  let box = try Sandbox()
  try box.standInStatus(status(links: false))
  try box.script("reminder.sh", "print -r -- \"reminder $*\" >> '\(box.folder.path)/calls'; [[ $1 == on ]] || { print -u2 no; exit 1 }")
  let m = SetupModel(runner: box.runner)
  await m.refresh()
  #expect(m.status?.notifies == false)
  #expect(await m.setNotifications(true) == nil)
  #expect(await m.setNotifications(false)?.contains("no") == true)
  #expect(box.calls == ["status", "reminder on", "status", "reminder off", "status"])
}

@Test func A85_one_line_for_the_background() throws {
  func status(router: String = Sample.router(), _ rest: String = "") throws -> Status {
    let s = Sample.status(router: router)
    return try Status(json: Data((s.prefix(upTo: s.lastIndex(of: "}")!) + rest + "}").utf8))
  }
  let on = Sample.router(installed: true, links: "router")
  let none = try status()
  #expect(none.backgroundWords == "Nothing is on in the background" && none.backgroundProblem == nil)
  let all = try status(router: on, #","borders":{"on":true,"running":true,"windOh":false},"shortcuts":true,"reminder":true"#)
  #expect(all.backgroundWords == "In the background: borders, links, shortcuts, notifications" && all.backgroundProblem == nil)
  #expect(try status(router: on).backgroundWords == "In the background: links")

  // What needs the user comes with it
  let stopped = on.replacingOccurrences(of: #""running":true"#, with: #""running":false"#)
  let both = try status(router: stopped, #","borders":{"on":true,"running":false,"windOh":false}"#)
  #expect(both.backgroundProblem == "Not running: borders, links")
  #expect(try status(router: Sample.router(installed: true, links: "other", app: "com.example.other")).backgroundProblem == "Another app has Claude's links")
  let earlier = on.replacingOccurrences(of: #""update":"none""#, with: #""update":"available""#)
  #expect(try status(router: earlier).backgroundProblem == "Claude Link Router can move into SecundOh")
  // None of its business when it doesn't route them
  #expect(try status(router: Sample.router(links: "other", app: "com.example.other")).backgroundProblem == nil)
}
