import Foundation
import Testing
@testable import SetupCore

private let main = RunningClaude(pid: 11, name: "Claude", folder: "/m")
private let work = RunningClaude(pid: 12, name: "Claude Work", folder: "/w")
private let work2 = RunningClaude(pid: 13, name: "Claude Work2", folder: "/w2")
private let id = "local_01234567-89ab-cdef-0123-456789abcdef"

/// Notes what the router asks for, and answers as the test says
@MainActor private final class StandIn: LinkServices {
  struct Failure: Error {}
  var running: [RunningClaude]
  /// What the second look finds
  var next: [RunningClaude]?
  var lastUsed: Int?
  var signIn = "ask"
  var front: Int?
  var having: [Int] = [], mainHasIt = false
  var choice: String?
  var listFails = false, sendFails = false, showFails = false
  var calls: [String] = [], shown: [Int] = []

  init(_ running: RunningClaude..., last: Int? = nil) {
    self.running = running
    lastUsed = last
  }

  func claudes() async throws -> [RunningClaude] {
    if listFails { throw Failure() }
    defer { if let next { running = next } }
    return running
  }
  func front(of pids: [Int]) -> Int? { front }
  func has(_ session: String, _ claude: RunningClaude) -> Bool { session == id && having.contains(claude.pid) }
  func mainHas(_ session: String) -> Bool { mainHasIt }
  func ask(_ what: String, _ names: [String], preselected: String?) async -> String? {
    calls.append("ask [\(names.joined(separator: "|"))] default [\(preselected ?? "")] about \(what)")
    return choice
  }
  func send(_ link: String, to pid: Int) throws {
    calls.append("send \(pid) \(link)")
    if sendFails { throw Failure() }
  }
  func show(_ pid: Int) throws {
    shown.append(pid)
    if showFails { throw Failure() }
  }
  func openMain(_ link: String) throws { calls.append("openmain \(link)") }
  func alert(_ text: String) { calls.append("alert \(text)") }

  func route(_ link: String) async -> [String] {
    await LinkRouter(self).route(link)
    return calls
  }
}

@Test func A43_the_list_of_running_copies() {
  #expect(RunningClaude.list("11\tClaude\t/m\nnonsense\n12\tClaude Work\t/My Data/w\n") ==
          [main, RunningClaude(pid: 12, name: "Claude Work", folder: "/My Data/w")])
}

@MainActor @Test func A43_none_or_one_copy_running() async {
  let new = "claude://claude.ai/new?q=1", signIn = "claude://claude.ai/magic-link#x:y"
  #expect(await StandIn().route(new) == ["openmain \(new)"])
  #expect(await StandIn(main).route(new) == ["send 11 \(new)"])
  #expect(await StandIn(work).route(signIn) == ["send 12 \(signIn)"])
}

@MainActor @Test func A44_an_ordinary_link_goes_to_the_last_used_copy() async {
  let u = "claude://claude.ai/chat/1"
  let a = StandIn(main, work, last: 12); a.front = 11
  #expect(await a.route(u) == ["send 12 \(u)"])
  // the last used one has quit, or none was seen: the window in front decides
  let b = StandIn(main, work, last: 99); b.front = 11
  #expect(await b.route(u) == ["send 11 \(u)"])
  let c = StandIn(main, work); c.front = 12
  #expect(await c.route(u) == ["send 12 \(u)"])
  // neither: it asks
  let d = StandIn(main, work); d.choice = "Claude Work"
  #expect(await d.route(u) == ["ask [Claude|Claude Work] default [] about a link", "send 12 \(u)"])
}

@MainActor @Test func A45_a_sign_in_link_asks_which_copy() async {
  let u = "claude://claude.ai/magic-link#secret"
  let a = StandIn(main, work, work2, last: 12); a.choice = "Claude"
  #expect(await a.route(u) == ["ask [Claude|Claude Work|Claude Work2] default [Claude Work] about a sign-in link", "send 11 \(u)"])
  // Cancel
  #expect(await StandIn(main, work, last: 12).route(u) == ["ask [Claude|Claude Work] default [Claude Work] about a sign-in link"])
}

@MainActor @Test func A46_sign_in_links_are_recognized() async {
  for u in ["claude://login/google-auth?code=1", "claude://login", "claude://claude.ai/magic-link#a",
            "claude://claude.ai/sso-callback?code=1", "claude://claude.ai/mcp-auth-callback/sdk?state=1",
            "CLAUDE://Claude.AI/magic-link", "claude://claude.ai//magic-link"] {
    #expect(await StandIn(main, work, last: 11).route(u).first?.hasPrefix("ask ") == true, "not seen as sign-in: \(u)")
  }
  for u in ["claude://claude.ai/new", "claude://claude.ai/magic-links", "claude://claude.ai/new?next=/magic-link",
            "claude://claude.ai/chat/magic-link", "claude://code/login", "claude://claude.ai", "claude://",
            "claude://claude.ai/new#/sso-callback"] {
    #expect(await StandIn(main, work, last: 11).route(u) == ["send 11 \(u)"])
  }
}

@MainActor @Test func A47_a_link_that_cannot_be_delivered_says_so() async {
  let u = "claude://claude.ai/new?q=secret"
  // it ended, or its process ID is now another copy, between choosing and sending
  let gone = StandIn(main, work, last: 12); gone.next = [main]
  let replaced = StandIn(work); replaced.next = [RunningClaude(pid: 12, name: "Claude", folder: "/m")]
  let unlisted = StandIn(main); unlisted.listFails = true
  for s in [gone, replaced, unlisted] {
    let calls = await s.route(u)
    #expect(calls.count == 1 && calls[0].hasPrefix("alert ") && calls[0].contains("again"))
  }
  // sending fails: not tried on another copy
  let failing = StandIn(main, work, last: 12); failing.sendFails = true
  let calls = await failing.route(u)
  #expect(calls.count == 2 && calls[0] == "send 12 \(u)" && calls[1].hasPrefix("alert "))
}

@Test func A48_the_links_are_taken_back_only_from_claude() {
  #expect(LinkRouter.takesBack(from: "com.anthropic.claudefordesktop"))
  for other in ["io.github.nijaba.secundoh", "com.example.other", ""] { #expect(!LinkRouter.takesBack(from: other)) }
}

@MainActor @Test func A49_a_link_is_never_shown() async {
  let u = "claude://claude.ai/magic-link?session=\(id)#SECRET"
  // every way it can end: chosen, canceled, gone, not sent, not listed, none running. Only send and openmain get the link
  for n in ["choice", "cancel", "gone", "fail", "list", "none"] {
    let s = n == "none" ? StandIn() : StandIn(main, work, last: 12)
    if n != "cancel" { s.choice = "Claude" }
    if n == "gone" { s.next = [work] }
    s.sendFails = n == "fail"
    s.listFails = n == "list"
    let others = await s.route(u).filter { !$0.hasPrefix("send ") && !$0.hasPrefix("openmain ") }
    #expect(others.allSatisfy { !$0.contains("SECRET") && !$0.contains("0123") }, "\(n)")
  }
}

@MainActor @Test func A50_a_session_link_goes_to_the_copy_that_has_it() async {
  for u in ["claude://claude.ai/epitaxy/\(id)", "claude://code/\(id)?x=1", "claude://code/continue?a=b&session=\(id)#c"] {
    let s = StandIn(main, work, last: 11); s.having = [12]
    #expect(await s.route(u) == ["send 12 \(u)"])
  }
  let u = "claude://claude.ai/epitaxy/\(id)"
  // no running copy has it
  let two = StandIn(main, work, last: 11); two.choice = "Claude Work"
  #expect(await two.route(u) == ["ask [Claude|Claude Work] default [Claude] about a link to a session that no running Claude has", "send 12 \(u)"])
  #expect(await StandIn(main, last: 11).route(u) == ["ask [Claude] default [Claude] about a link to a session that no running Claude has"])
  // nothing running
  let mine = StandIn(); mine.mainHasIt = true
  #expect(await mine.route(u) == ["openmain \(u)"])
  let none = await StandIn().route(u)
  #expect(none.count == 1 && none[0].hasPrefix("alert ") && none[0].contains("session"))
  // not a session's ID, or only text in the link: the last used copy, without looking
  for u in ["claude://claude.ai/new?q=\(id)", "claude://claude.ai/epitaxy/local_../../x", "claude://claude.ai/epitaxy/\(id)0",
            "claude://claude.ai/epitaxy/local_0123456789abcdef0123456789abcdef0123", "claude://claude.ai/local_sessions/new"] {
    let s = StandIn(main, work, last: 11); s.having = [12]
    #expect(await s.route(u) == ["send 11 \(u)"])
  }
  // a sign-in link stays one
  let signIn = StandIn(main, work, last: 11); signIn.having = [12]
  #expect(await signIn.route("claude://claude.ai/mcp-auth-callback/sdk?session=\(id)").first?.hasSuffix("about a sign-in link") == true)
}

@Test func A51_a_copy_has_a_session_if_its_folder_has_the_file() throws {
  let box = try Sandbox(), d = box.home.appending(path: "My Data/desktop").path
  func put(_ path: String) throws {
    let f = URL(filePath: d + "/" + path)
    try FileManager.default.createDirectory(at: f.deletingLastPathComponent(), withIntermediateDirectories: true)
    try Data().write(to: f)
  }
  #expect(!SessionFiles.folder(d, has: id))
  try put("claude-code-sessions/a/b/\(id)0.json")
  try put("claude-code-sessions/\(id).json")
  try put("claude-code-sessions/file")
  #expect(!SessionFiles.folder(d, has: id))
  try put("local-agent-mode-sessions/c/e/\(id).json")
  #expect(SessionFiles.folder(d, has: id))
  try FileManager.default.removeItem(atPath: d + "/local-agent-mode-sessions")
  try put("claude-code-sessions/a/b/\(id).json")
  #expect(SessionFiles.folder(d, has: id))
}

@MainActor @Test func A52_the_copy_that_got_the_link_is_shown() async {
  let u = "claude://claude.ai/new"
  let sent = StandIn(main, work, last: 12)
  _ = await sent.route(u)
  #expect(sent.shown == [12])
  // showing it fails: the link has arrived, so no alert and no second send
  let hidden = StandIn(main, last: 11); hidden.showFails = true
  #expect(await hidden.route(u) == ["send 11 \(u)"])
  #expect(hidden.shown == [11])
  // not sent, or canceled
  let failed = StandIn(main, last: 11); failed.sendFails = true
  _ = await failed.route(u)
  #expect(failed.shown.isEmpty)
  let canceled = StandIn(main, work, last: 11)
  _ = await canceled.route("claude://login/x")
  #expect(canceled.shown.isEmpty)
}

@MainActor @Test func A53_the_sign_in_setting_chooses_the_copy() async {
  let u = "claude://claude.ai/magic-link#x", o = "claude://claude.ai/new"
  func with(_ setting: String, _ s: StandIn) -> StandIn { s.signIn = setting; return s }
  // last
  #expect(await with("last", StandIn(main, work, last: 12)).route(u) == ["send 12 \(u)"])
  let front = with("last", StandIn(main, work)); front.front = 11
  #expect(await front.route(u) == ["send 11 \(u)"])
  #expect(await with("last", StandIn(main, work)).route(u) == ["ask [Claude|Claude Work] default [] about a sign-in link"])
  #expect(await with("last", StandIn(work)).route(u) == ["send 12 \(u)"])
  #expect(await with("last", StandIn()).route(u) == ["openmain \(u)"])

  // one copy, whichever was used last
  #expect(await with("Claude Work", StandIn(main, work, work2, last: 13)).route(u) == ["send 12 \(u)"])
  #expect(await with("Claude", StandIn(main, work, last: 12)).route(u) == ["send 11 \(u)"])
  // it isn't running: ask, even with one copy
  let two = with("Claude Work", StandIn(main, work2, last: 13)); two.choice = "Claude"
  let asked = await two.route(u)
  #expect(asked.count == 2 && asked[0].hasPrefix("ask [Claude|Claude Work2] default [Claude Work2] about a sign-in link") && asked[1] == "send 11 \(u)")
  let one = await with("Claude Work", StandIn(main)).route(u)
  #expect(one.count == 1 && one[0].hasPrefix("ask [Claude] default "))
  // none running
  let none = await with("Claude Work", StandIn()).route(u)
  #expect(none.count == 1 && none[0].hasPrefix("alert ") && none[0].contains("Claude Work"))
  #expect(await with("Claude", StandIn()).route(u) == ["openmain \(u)"])

  // other links aren't changed by it
  #expect(await with("Claude Work", StandIn(main, work, last: 11)).route(o) == ["send 11 \(o)"])
  #expect(await with("Claude Work", StandIn()).route(o) == ["openmain \(o)"])
}
