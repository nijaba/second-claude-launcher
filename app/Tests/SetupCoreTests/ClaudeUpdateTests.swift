import Foundation
import Testing
@testable import SetupCore

// Which Claudes are open, and what status.sh says of the update
private struct Mac {
  var open: Set<String> = ["Claude", "Work"]
  var unknown = false
  var copies = ["Work", "Play"]
  var claude = "1.2.3", waits = "1.2.4", installing = "yes"

  var status: Status {
    get throws {
      func running(_ name: String) -> String { unknown ? "unknown" : open.contains(name) ? "yes" : "no" }
      let plain = Sample.status(main: running("Claude"), copies: copies.map { Sample.copy($0, running: running($0)) })
        .replacingOccurrences(of: "\"version\":\"1.2.3\"", with: "\"version\":\"\(claude)\"")
      let more = ",\"claudeUpdate\":{\"version\":\"\(waits)\",\"installing\":\"\(unknown ? "unknown" : installing)\"}}"
      return try Status(json: Data((plain.prefix(upTo: plain.lastIndex(of: "}")!) + more).utf8))
    }
  }

  mutating func install() { (claude, waits, installing) = ("1.2.4", "", "no") }
}

@MainActor private final class Desk {
  var mac = Mac()
  var opened: [String] = []
  var broken: Set<String> = []
  private(set) lazy var update = ClaudeUpdate { [unowned self] one in
    opened.append(one.name)
    return broken.contains(one.name) ? "no" : nil
  }
  private var now = Date(timeIntervalSince1970: 1_000_000)

  /// Lets that time pass, then looks
  func look(after seconds: TimeInterval = 2) async throws {
    now += seconds
    await update.follow(try mac.status, now: now)
  }
  func begin() { update.begin(now: now) }
}

@MainActor @Test func A69_an_update_that_waits_is_said() async throws {
  let desk = Desk()
  // status.sh of an earlier version says nothing of it
  await desk.update.follow(try Status(json: Data(Sample.status(copies: [Sample.copy()]).utf8)), now: Date())
  #expect(desk.update.waiting == nil && desk.update.notices.isEmpty)
  // without a second Claude it's Claude's own business
  desk.mac.copies = []
  try await desk.look()
  #expect(desk.update.waiting == nil)

  desk.mac.copies = ["Work", "Play"]
  try await desk.look()
  #expect(desk.update.waiting == "1.2.4" && desk.update.notices.isEmpty)
  try await desk.look(after: 14 * 60)
  #expect(desk.update.notices.isEmpty)
  try await desk.look(after: 61)
  let notice = try #require(desk.update.notices.first)
  #expect(notice.kind == .claude && (notice.title + notice.body).contains("1.2.4"))
  // once for each version
  let memory = try #require(UserDefaults(suiteName: "test-\(UUID().uuidString)"))
  #expect(Notice.new(desk.update.notices, memory: memory) == [notice])
  notice.remember(memory: memory)
  #expect(Notice.new(desk.update.notices, memory: memory).isEmpty)
  // also after SecundOh has started again, when it isn't said for the first 15 minutes
  #expect(Notice.new([], memory: memory).isEmpty)
  #expect(Notice.new([notice], memory: memory).isEmpty)
  desk.mac.waits = "1.2.5"
  try await desk.look()
  #expect(desk.update.notices.isEmpty)
  try await desk.look(after: 16 * 60)
  #expect(Notice.new(desk.update.notices, memory: memory).map(\.kind) == [.claude])

  desk.mac.install()
  try await desk.look()
  #expect(desk.update.waiting == nil && desk.update.notices.isEmpty && desk.opened.isEmpty)
}

@MainActor @Test func A70_those_that_were_open_are_opened_again() async throws {
  let desk = Desk()
  desk.begin()
  #expect(desk.update.phase == .idle)    // nothing waits
  try await desk.look()
  desk.begin()
  #expect(desk.update.phase == .quitting)
  #expect(desk.update.noted.map(\.name) == ["Claude", "Work"] && desk.update.noted.allSatisfy(\.isOpen))
  #expect(desk.update.noted.map(\.words) == ["Claude", "Claude Work"])
  desk.mac.open = ["Work"]
  try await desk.look()
  #expect(desk.update.noted.map(\.isOpen) == [false, true])
  desk.mac.open = []
  try await desk.look()
  #expect(desk.update.phase == .installing)
  try await desk.look(after: 60)
  // the new version is there, but the installer hasn't ended
  desk.mac.claude = "1.2.4"
  try await desk.look()
  #expect(desk.opened.isEmpty)
  desk.mac.install()
  try await desk.look()
  #expect(desk.opened == ["Claude", "Work"])
  #expect(desk.update.phase == .idle && desk.update.noted.isEmpty)
  #expect(desk.update.message?.contains("1.2.4") == true)
  desk.mac.open = ["Claude", "Work"]
  try await desk.look()
  try await desk.look()
  #expect(desk.opened.count == 2 && desk.update.closed.isEmpty)

  // the installer opened the main one itself
  let other = Desk()
  try await other.look()
  other.begin()
  other.mac.open = []
  try await other.look()
  other.mac.install()
  other.mac.open = ["Claude"]
  try await other.look()
  #expect(other.opened == ["Work"])

  // Cancel, or nothing clicked
  for cancels in [true, false] {
    let desk = Desk()
    try await desk.look()
    if cancels { desk.begin(); desk.update.cancel() }
    desk.mac.open = []
    try await desk.look()
    desk.mac.install()
    try await desk.look()
    #expect(desk.opened.isEmpty && desk.update.phase == .idle)
  }
}

@MainActor @Test func A71_it_does_not_wait_for_ever() async throws {
  let desk = Desk()
  try await desk.look()
  desk.begin()
  desk.mac.open = ["Work"]
  try await desk.look(after: 29 * 60)
  #expect(desk.update.phase == .quitting)
  try await desk.look(after: 61)
  #expect(desk.update.phase == .idle && desk.update.message?.contains("Claude Work") == true)
  desk.mac.open = []
  desk.mac.install()
  try await desk.look()
  #expect(desk.opened.isEmpty)

  let slow = Desk()
  try await slow.look()
  slow.begin()
  slow.mac.open = []
  try await slow.look()
  try await slow.look(after: 119)
  #expect(slow.update.phase == .installing)
  try await slow.look()
  #expect(slow.update.phase == .idle && slow.update.message != nil && slow.opened.isEmpty)
}

@MainActor @Test func A72_an_update_that_did_not_go_in() async throws {
  let desk = Desk()
  desk.broken = ["Work"]
  try await desk.look()
  desk.begin()
  desk.mac.open = []
  desk.mac.installing = "no"
  try await desk.look()
  // the installer is given a moment to start
  try await desk.look(after: 5)
  #expect(desk.opened.isEmpty)
  try await desk.look(after: 6)
  #expect(desk.opened == ["Claude", "Work"] && desk.update.phase == .idle)
  let message = try #require(desk.update.message)
  #expect(message.contains("wasn't updated") && message.contains("Claude Work couldn't be opened"))
}

@MainActor @Test func A73_one_opened_meanwhile_is_waited_for() async throws {
  let desk = Desk()
  try await desk.look()
  desk.begin()
  desk.mac.open = ["Play"]
  try await desk.look()
  #expect(desk.update.noted.map(\.name) == ["Claude", "Work", "Play"] && desk.update.phase == .quitting)
  desk.mac.unknown = true
  try await desk.look(after: 300)
  #expect(desk.update.noted.map(\.isOpen) == [false, false, true] && desk.update.phase == .quitting)
  desk.mac.unknown = false
  desk.mac.open = []
  try await desk.look()
  #expect(desk.update.phase == .installing)
  desk.mac.open = ["Work"]
  try await desk.look()
  #expect(desk.update.phase == .quitting && desk.opened.isEmpty)
  desk.mac.open = []
  try await desk.look()
  desk.mac.unknown = true
  try await desk.look()
  #expect(desk.opened.isEmpty)
  desk.mac.unknown = false
  desk.mac.install()
  try await desk.look()
  #expect(desk.opened == ["Claude", "Work", "Play"])
}

@MainActor @Test func A74_a_second_claude_that_closed_is_asked_about() async throws {
  let desk = Desk()
  try await desk.look()
  #expect(desk.update.closed.isEmpty)    // Play was closed before
  desk.mac.open = []
  try await desk.look()
  #expect(desk.update.closed.map(\.name) == ["Work"])    // not the main one
  let notice = try #require(desk.update.notices.first)
  #expect(notice.kind == .closed && notice.title.contains("Claude Work"))
  await desk.update.reopenClosed()
  #expect(desk.opened == ["Work"] && desk.update.closed.isEmpty)

  // left closed: not asked again
  desk.mac.open = ["Claude", "Work"]
  try await desk.look()
  desk.mac.open = ["Claude"]
  try await desk.look()
  desk.update.leaveClosed()
  try await desk.look()
  #expect(desk.update.closed.isEmpty && desk.opened.count == 1)

  // the user opened it again
  desk.mac.open = ["Claude", "Work"]
  try await desk.look()
  desk.mac.open = ["Claude"]
  try await desk.look()
  desk.mac.open = ["Claude", "Work"]
  try await desk.look()
  #expect(desk.update.closed.isEmpty)

  // Update Claude opens it too
  desk.mac.open = ["Claude"]
  try await desk.look()
  desk.begin()
  #expect(desk.update.noted.map(\.name) == ["Claude", "Work"] && desk.update.noted.map(\.isOpen) == [true, false])
  desk.mac.open = []
  try await desk.look()
  desk.mac.install()
  try await desk.look()
  #expect(desk.opened == ["Work", "Claude", "Work"])

  // the update went in meanwhile
  let late = Desk()
  try await late.look()
  late.mac.open = []
  try await late.look()
  let before = late.update.notices.first
  late.mac.install()
  late.mac.open = ["Claude"]
  try await late.look()
  #expect(late.update.closed.map(\.name) == ["Work"] && late.update.waiting == nil)
  #expect(late.update.notices.first?.title == "Claude was updated" && late.update.notices.first?.id != before?.id)
  #expect(late.opened.isEmpty)

  // removed meanwhile
  late.mac.copies = ["Play"]
  try await late.look()
  #expect(late.update.closed.isEmpty)
}
