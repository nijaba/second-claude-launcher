import Foundation
import Testing
@testable import SetupCore

private let orgA = "11111111-2222-3333-4444-555555555555", orgB = "66666666-7777-8888-9999-000000000000"
private let now = Date(timeIntervalSince1970: 1_800_000_000)
private let hour = 3600.0, day = 86400.0

/// One of Claude's records, some seconds before now
private func sample(_ ago: Double, _ u: String, org: String = orgA) -> String {
  "{\"t\":\(Int((now.timeIntervalSince1970 - ago) * 1000) + 7),\"org\":\"\(org)\",\"u\":\(u)}"
}

@MainActor private final class Place {
  let box: Sandbox
  let file: URL
  var usage: UsageHistory

  /// The main Claude and "Work", with their data folders in the sandbox
  init() throws {
    box = try Sandbox()
    file = box.home.appending(path: "Library/Application Support/SecundOh/usage.json")
    usage = UsageHistory(runner: box.runner, file: file)
    try box.standInStatus(Sample.status(copies: [Sample.copy("Work")]).replacingOccurrences(of: "/Users/x/", with: box.home.path + "/"))
    for f in [main, work] { try FileManager.default.createDirectory(at: f, withIntermediateDirectories: true) }
  }

  var main: URL { box.home.appending(path: "Library/Application Support/Claude") }
  /// As the launcher starts it: Claude's own files are in "desktop" in a second Claude's folder
  var work: URL { box.home.appending(path: ".claude-instances/work/desktop") }
  func record(_ samples: [String], in folder: URL) throws { try record("{\"version\":2,\"samples\":[\(samples.joined(separator: ","))]}", in: folder) }
  func record(_ text: String, in folder: URL) throws {
    try text.write(to: folder.appending(path: "plan-usage-history.json"), atomically: true, encoding: .utf8)
  }
  var saved: String { (try? String(contentsOf: file, encoding: .utf8)) ?? "" }
  /// As after SecundOh was quit and opened again
  func reopen() { usage = UsageHistory(runner: box.runner, file: file) }
}

@MainActor @Test func A76_the_last_figures_of_each_claude() async throws {
  let p = try Place()
  try p.record([sample(9000, #"{"fh":90,"sd":91}"#), sample(60, #"{"fh":12.6,"sd":0,"so":44}"#)], in: p.main)
  await p.usage.record(now: now)
  #expect(p.usage.problem == nil)
  #expect(p.usage.claudes.map(\.name) == ["Claude", "Claude Work"])
  let first = try #require(p.usage.claudes[0].account?.latest(now: now))
  #expect(first.fiveHour == 13 && first.week == 0 && abs(first.at.timeIntervalSince(now) + 60) < 2)
  #expect(p.usage.claudes[1].account == nil && !p.usage.claudes[1].unreadable)

  // Over 5 hours, then over 7 days
  try p.record([sample(5 * hour + 60, #"{"fh":50,"sd":61}"#)], in: p.work)
  await p.usage.record(now: now)
  let work = try #require(p.usage.claudes[1].account)
  #expect(work.latest(now: now)?.fiveHour == nil && work.latest(now: now)?.week == 61)
  #expect(work.latest(now: now + 7 * day)?.week == nil)
}

@MainActor @Test(arguments: ["damaged", "", "[]", #"{"samples":{}}"#, #"{"samples":[{"when":1}]}"#])
func A76_a_record_that_cannot_be_read(text: String) async throws {
  let p = try Place()
  try p.record(text, in: p.work)
  await p.usage.record(now: now)
  #expect(p.usage.claudes[1].unreadable && p.usage.claudes[1].account == nil)
}

@MainActor @Test func A76_odd_samples_are_left_out() async throws {
  let p = try Place()
  try p.record([sample(-9000, #"{"fh":5,"sd":6}"#), sample(50, #"{"fh":"x","sd":-4}"#), sample(40, "{}"), sample(30, #"{"sd":7}"#)], in: p.work)
  await p.usage.record(now: now)
  #expect(p.usage.claudes[1].account?.samples.map(\.week) == [7])
}

@MainActor @Test func A76_it_says_why_it_could_not_look() async throws {
  let p = try Place()
  try p.box.script("status.sh", "print -u2 'It broke.'; exit 1")
  await p.usage.record(now: now)
  #expect(p.usage.problem?.contains("It broke.") == true && p.saved.isEmpty)
}

@MainActor @Test func A77_the_copy_goes_further_back_than_claude() async throws {
  let p = try Place()
  try p.record([sample(20 * day, #"{"sd":10}"#), sample(day, #"{"sd":20}"#)], in: p.main)
  await p.usage.record(now: now)
  let first = p.saved
  await p.usage.record(now: now)
  #expect(p.saved == first && !first.isEmpty)

  // Claude has dropped the oldest
  p.reopen()
  try p.record([sample(day, #"{"sd":20}"#), sample(60, #"{"sd":30}"#)], in: p.main)
  await p.usage.record(now: now)
  #expect(p.usage.claudes[0].account?.samples.map(\.week) == [10, 20, 30])
  // Its file gone, or damaged, changes nothing here
  try p.record("damaged", in: p.main)
  await p.usage.record(now: now)
  #expect(p.usage.claudes[0].account?.samples.count == 3)
  // A year
  await p.usage.record(now: now + 350 * day)
  #expect(p.usage.claudes[0].account?.samples.map(\.week) == [20, 30])
}

@MainActor @Test func A77_it_is_private_and_without_the_id() async throws {
  let p = try Place()
  try p.record([sample(60, #"{"fh":1,"sd":2}"#)], in: p.main)
  await p.usage.record(now: now)
  #expect(!p.saved.isEmpty && !p.saved.contains("11111111") && !p.saved.contains(orgA.prefix(8)))
  func mode(_ path: String) throws -> Int? { try FileManager.default.attributesOfItem(atPath: path)[.posixPermissions] as? Int }
  #expect(try mode(p.file.path) == 0o600 && mode(p.file.deletingLastPathComponent().path) == 0o700)
}

@MainActor @Test func A77_once_a_day() async throws {
  let p = try Place()
  await p.usage.recordIfDue(now: now)
  #expect(p.box.calls.count == 1)
  p.reopen()
  await p.usage.recordIfDue(now: now + 23 * hour)
  #expect(p.box.calls.count == 1)
  await p.usage.recordIfDue(now: now + 25 * hour)
  #expect(p.box.calls.count == 2)
  // The clock was set back
  await p.usage.recordIfDue(now: now)
  #expect(p.box.calls.count == 3)
}

@MainActor @Test func A77_a_deleted_data_folder_loses_its_history() async throws {
  let p = try Place()
  for f in [p.main, p.work] { try p.record([sample(60, #"{"sd":2}"#)], in: f) }
  let model = SetupModel(runner: p.box.runner, usage: p.usage)
  await model.refresh()
  await p.usage.record(now: now)
  #expect(p.saved.contains("instances"))
  // Removed with its data, in the app
  try p.box.script("uninstall.sh", "rm -r '\(p.work.deletingLastPathComponent().path)'")
  try p.box.standInStatus(Sample.status().replacingOccurrences(of: "/Users/x/", with: p.box.home.path + "/"))
  await model.perform(.remove(name: "Work"))
  #expect(!p.saved.contains("instances") && p.saved.contains("Application Support"))
}

@MainActor @Test func A77_a_removed_claude_whose_data_stays_keeps_it() async throws {
  let p = try Place()
  try p.record([sample(60, #"{"sd":2}"#)], in: p.work)
  await p.usage.record(now: now)
  try p.box.standInStatus(Sample.status().replacingOccurrences(of: "/Users/x/", with: p.box.home.path + "/"))
  await p.usage.record(now: now)
  #expect(p.saved.contains("instances") && p.usage.claudes.map(\.name) == ["Claude"])
}

@MainActor @Test(arguments: ["damaged", #"{"format":2,"later":true}"#])
func A77_a_saved_file_it_cannot_read_is_left(text: String) async throws {
  let p = try Place()
  try FileManager.default.createDirectory(at: p.file.deletingLastPathComponent(), withIntermediateDirectories: true)
  try text.write(to: p.file, atomically: true, encoding: .utf8)
  try p.record([sample(60, #"{"sd":2}"#)], in: p.main)
  p.reopen()
  await p.usage.record(now: now)
  #expect(p.saved == text && p.usage.problem != nil)
  #expect(p.usage.claudes[0].account?.latest(now: now)?.week == 2)
}

@MainActor @Test func A78_one_account_for_each_claude() async throws {
  let p = try Place()
  // The main one used B, now Work's, and an account that no Claude uses now
  try p.record([sample(30 * hour, #"{"sd":99}"#, org: "gone"), sample(20 * hour, #"{"sd":10}"#, org: orgB), sample(2 * hour, #"{"sd":5}"#), sample(hour, #"{"sd":6}"#)], in: p.main)
  try p.record([sample(10 * hour, #"{"sd":4}"#), sample(3 * hour, #"{"sd":20}"#, org: orgB)], in: p.work)
  await p.usage.record(now: now)
  #expect(p.usage.claudes.map(\.name) == ["Claude", "Claude Work"])
  #expect(p.usage.claudes.map { $0.account?.samples.map(\.week) } == [[4, 5, 6], [10, 20]])
  // The records of the others are kept, in case that account is used again
  try p.record([sample(60, #"{"sd":1}"#, org: "gone")], in: p.main)
  await p.usage.record(now: now)
  #expect(p.usage.claudes[0].account?.samples.map(\.week) == [99, 1])
}

@MainActor @Test func A78_two_claudes_in_one_organization_stay_apart() async throws {
  let p = try Place()
  try p.record([sample(2 * hour, #"{"sd":5}"#), sample(hour, #"{"sd":6}"#)], in: p.main)
  try p.record([sample(3 * hour, #"{"sd":40}"#)], in: p.work)
  await p.usage.record(now: now)
  #expect(p.usage.claudes.map { $0.account?.samples.map(\.week) } == [[5, 6], [40]])
}

@MainActor @Test func A78_where_the_line_stops() async throws {
  let p = try Place()
  let ago: [(Double, Int)] = [(100, 10), (98, 30), (97, 30), (60, 50), (50, 90), (49, 4), (48, 6)]
  try p.record(ago.map { sample($0.0 * hour, "{\"sd\":\($0.1)}") } + [sample(47 * hour, #"{"fh":3}"#)], in: p.main)
  await p.usage.record(now: now)
  let account = try #require(p.usage.claudes[0].account)
  #expect(account.weekLines.map { $0.compactMap(\.week) } == [[10, 30, 30], [50, 90], [4, 6]])
}

@MainActor @Test func A78_the_highest_of_each_day() async throws {
  let p = try Place()
  var utc = Calendar(identifier: .gregorian)
  utc.timeZone = .gmt
  // now is 08:00 there
  let ago: [(Double, String)] = [(33, #"{"fh":9}"#), (20, #"{"fh":70}"#), (10, #"{"fh":20}"#), (9, #"{"sd":99}"#), (7, #"{"fh":40}"#), (1, #"{"fh":5}"#)]
  try p.record(ago.map { sample($0.0 * hour, $0.1) }, in: p.main)
  await p.usage.record(now: now)
  #expect(p.usage.claudes[0].account?.dailyPeaks(calendar: utc).map(\.fiveHour) == [9, 70, 40])
}

private func memory() -> UserDefaults { UserDefaults(suiteName: "secundoh-test-\(UUID().uuidString)")! }

@MainActor @Test func A79_a_warning_from_80_percent() async throws {
  let p = try Place(), memory = memory()
  try p.record([sample(600, #"{"fh":99,"sd":79}"#)], in: p.main)
  try p.record([sample(600, #"{"fh":3,"sd":82}"#)], in: p.work)
  await p.usage.record(now: now)
  let given = p.usage.warnings(now: now, memory: memory)
  #expect(given.map(\.title) == ["Claude Work has used 82% of its weekly limit"])
  #expect(given.first?.body.contains("10 minutes ago") == true && given.first?.kind == .limit)
  try p.record([sample(300, #"{"sd":80}"#)], in: p.main)
  await p.usage.record(now: now)
  #expect(p.usage.warnings(now: now, memory: memory).count == 2)
  // A day old: the limit may have started again
  #expect(p.usage.warnings(now: now + day, memory: memory).isEmpty)
}

@MainActor @Test func A80_once_for_each_week() async throws {
  let p = try Place(), memory = memory()
  try p.record([sample(600, #"{"sd":82}"#)], in: p.main)
  try p.record([sample(600, #"{"sd":85}"#, org: orgB)], in: p.work)
  await p.usage.record(now: now)
  let both = p.usage.warnings(now: now, memory: memory)
  #expect(both.count == 2 && Set(both.map(\.identifier)).count == 2)
  both[0].remember(memory: memory)
  #expect(p.usage.warnings(now: now, memory: memory) == [both[1]])
  both[1].remember(memory: memory)

  // Higher, and after a restart
  p.reopen()
  try p.record([sample(600, #"{"sd":82}"#), sample(60, #"{"sd":95}"#)], in: p.main)
  await p.usage.record(now: now)
  #expect(p.usage.warnings(now: now, memory: memory).isEmpty)
  // The other notices don't make it forget
  _ = Notice.new([], memory: memory)
  #expect(p.usage.warnings(now: now, memory: memory).isEmpty)
  // A new week, seen under 80% or not
  try p.record([sample(-2 * day, #"{"sd":3}"#), sample(-3 * day, #"{"sd":81}"#)], in: p.main)
  try p.record([sample(-7 * day, #"{"sd":88}"#, org: orgB)], in: p.work)
  await p.usage.record(now: now + 3 * day)
  #expect(p.usage.warnings(now: now + 3 * day, memory: memory).map(\.title) == ["Claude has used 81% of its weekly limit"])
  await p.usage.record(now: now + 7 * day)
  #expect(p.usage.warnings(now: now + 7 * day, memory: memory).map(\.title) == ["Claude Work has used 88% of its weekly limit"])
}

@MainActor @Test func A81_read_only_when_changed() async throws {
  let p = try Place()
  try p.record([sample(600, #"{"sd":10}"#)], in: p.main)
  await p.usage.recordIfChanged(now: now)
  await p.usage.recordIfChanged(now: now)
  #expect(p.box.calls.count == 1)
  // Work has its first record
  try p.record([sample(60, #"{"sd":20}"#)], in: p.work)
  await p.usage.recordIfChanged(now: now)
  #expect(p.box.calls.count == 2 && p.usage.claudes[1].account?.samples.map(\.week) == [20])
  await p.usage.recordIfChanged(now: now)
  #expect(p.box.calls.count == 2)
}
