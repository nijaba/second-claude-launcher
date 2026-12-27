import Foundation
import Testing
@testable import SetupCore

private func memory() throws -> UserDefaults { try #require(UserDefaults(suiteName: "secundoh-test-\(UUID().uuidString)")) }

@MainActor private func model(_ box: Sandbox, _ memory: UserDefaults, version: String = "0.6.0", answer: String = "print 0.7.0") throws -> SetupModel {
  try box.script("self-update.sh", "print -r -- \"self $*\" >> '\(box.folder.path)/calls'\ncase $1 in check) \(answer) ;; get) print ready ;; esac")
  return SetupModel(runner: box.runner, update: AppUpdate(runner: box.runner, version: version, memory: memory))
}

private extension Sandbox { var updateCalls: [String] { calls.filter { $0.hasPrefix("self") } } }

@MainActor @Test func A61_nothing_is_asked_until_the_user_wants_it() async throws {
  let box = try Sandbox(), kept = try memory(), now = Date(timeIntervalSince1970: 1_000_000)
  try box.standInStatus()
  let m = try model(box, kept)
  #expect(!m.update.isDaily)
  await m.update.checkIfDue(now: now)
  #expect(box.updateCalls.isEmpty && m.update.newVersion == nil)

  m.update.isDaily = true
  await m.update.checkIfDue(now: now)
  await m.update.checkIfDue(now: now + 23 * 3600)
  #expect(box.updateCalls == ["self check"] && m.update.newVersion == "0.7.0")
  await m.update.checkIfDue(now: now + 25 * 3600)
  #expect(box.updateCalls.count == 2)
  // kept for the next start, the setting and the date included
  let next = try model(box, kept)
  #expect(next.update.isDaily && next.update.newVersion == "0.7.0")
  await next.update.checkIfDue(now: now + 26 * 3600)
  #expect(box.updateCalls.count == 2)
  // that version is the one that runs now
  #expect(try model(box, kept, version: "0.7.0").update.newVersion == nil)
}

@MainActor @Test func A62_a_check_by_the_user_always_answers() async throws {
  let box = try Sandbox()
  try box.standInStatus()
  let none = try model(box, memory(), answer: ":")
  await none.update.check()
  #expect(none.update.newVersion == nil && none.update.message?.contains("0.6.0") == true)
  let failing = try model(box, memory(), answer: "print -u2 no GitHub; exit 1")
  await failing.update.check()
  #expect(failing.update.newVersion == nil && failing.update.message?.contains("no GitHub") == true)
  // the daily one says nothing if it fails, and tries again before a day has passed
  let daily = try model(box, memory(), answer: "exit 1"), now = Date(timeIntervalSince1970: 1_000_000)
  daily.update.isDaily = true
  await daily.update.checkIfDue(now: now)
  #expect(daily.update.message == nil)
  let before = box.updateCalls.count
  await daily.update.checkIfDue(now: now + 2 * 3600)
  #expect(box.updateCalls.count == before + 1)
  // an answer that isn't a version isn't one
  let odd = try model(box, memory(), answer: "print '0.7.0 && more'")
  await odd.update.check()
  #expect(odd.update.newVersion == nil)
}

@MainActor @Test func A63_update_gets_it_then_hands_over_once() async throws {
  let box = try Sandbox()
  try box.standInStatus()
  let m = try model(box, memory())
  await m.refresh()
  #expect(await !m.updateItself(processID: 42))    // none known
  await m.update.check()
  #expect(await m.updateItself(processID: 42))
  #expect(box.updateCalls == ["self check", "self get 0.7.0", "self start 42"])

  // it can't be built: SecundOh goes on, and says why
  try box.script("self-update.sh", "print -r -- \"self $*\" >> '\(box.folder.path)/calls'; [[ $1 != get ]] || { print -u2 needs Xcode; exit 1 }")
  #expect(await !m.updateItself(processID: 42))
  #expect(m.update.message?.contains("needs Xcode") == true && !m.update.isInstalling && m.canChange)
  #expect(box.updateCalls.filter { $0.hasPrefix("self start") }.count == 1)
}

@MainActor @Test func A64_the_new_one_updates_the_second_claudes_and_says_how_it_went() async throws {
  let box = try Sandbox(), kept = try memory()
  try box.standInStatus(Sample.status(copies: [Sample.copy(update: "available")]))
  try box.script("update.sh", "print -r -- update >> '\(box.folder.path)/calls'; print Updated: Claude Work.")
  let m = try model(box, kept, version: "0.7.0")
  await m.refresh()
  await m.finishUpdate()    // no update has just been made
  #expect(!box.calls.contains("update"))
  kept.set("0.7.0", forKey: "updatedTo")
  await m.finishUpdate()
  await m.finishUpdate()
  #expect(box.calls.filter { $0 == "update" }.count == 1)
  #expect(m.update.message?.contains("0.7.0") == true && m.report?.message.contains("Claude Work") == true)

  m.update.message = nil
  kept.set("It couldn't be replaced.", forKey: "updateProblem")
  await m.finishUpdate()
  #expect(m.update.message == "It couldn't be replaced.")
  #expect(kept.string(forKey: "updateProblem") == nil && box.calls.filter { $0 == "update" }.count == 1)
}

@Test func A65_a_notice_for_a_new_version() throws {
  let status = try Status(json: Data(Sample.status().utf8))
  #expect(Notice.all(status).isEmpty)
  let found = Notice.all(status, newVersion: "0.7.0")
  #expect(found.map(\.kind) == [.release] && found[0].title.contains("0.7.0") && found[0].id == "0.7.0")
}

@MainActor @Test func A63_no_swap_waiting_means_no_quit() async throws {
  let box = try Sandbox()
  try box.standInStatus()
  // the state can't be read any more once it is built
  try box.script("self-update.sh", "print -r -- \"self $*\" >> '\(box.folder.path)/calls'\ncase $1 in check) print 0.7.0 ;; get) print 'exit 1' > '\(box.scripts.path)/status.sh' ;; esac")
  let m = SetupModel(runner: box.runner, update: AppUpdate(runner: box.runner, version: "0.6.0", memory: try memory()))
  await m.refresh()
  await m.update.check()
  let quits = await m.updateItself(processID: 42)
  #expect(quits == box.updateCalls.contains("self start 42"))
}
