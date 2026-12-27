import Foundation
import Testing
@testable import SetupCore

// The guided first sign-in (docs/design.md, D53) and the reminder after a Claude update (D54)

private func copy(_ name: String = "Work", running: String = "no", signedIn: String = "no", reopen: Bool = false) -> String {
  Sample.copy(name, running: running).dropLast() + ",\"signedIn\":\"\(signedIn)\",\"reopen\":\(reopen)}"
}

private func router(signIn: String) -> String {
  Sample.router(installed: true, links: "router").replacingOccurrences(of: "\"signIn\":\"ask\"", with: "\"signIn\":\"\(signIn)\"")
}

private func status(main: String = "no", _ copies: [String], router: String = Sample.router()) throws -> Status {
  try Status(json: Data(Sample.status(main: main, copies: copies, router: router).utf8))
}

@MainActor private func memory() -> UserDefaults {
  let name = "secundoh-test-\(UUID().uuidString)"
  let defaults = UserDefaults(suiteName: name)!
  defaults.removePersistentDomain(forName: name)
  return defaults
}

@MainActor @Test func A29_only_a_copy_never_signed_in_is_guided() throws {
  let guide = SignInGuide(memory: memory())
  // yes, unknown, or an answer without it: not guided
  guide.follow(try status([copy("Work", signedIn: "yes"), copy("Play", signedIn: "unknown"), Sample.copy("Old")]))
  #expect(guide.current == nil)
  guide.follow(try status([copy("Work", signedIn: "yes"), copy("Studio")]))
  #expect(guide.current?.copy.name == "Studio")
}

@MainActor @Test func A29_the_steps_follow_the_state() throws {
  let guide = SignInGuide(memory: memory())
  guide.follow(try status(main: "yes", [copy("Play", running: "unknown", signedIn: "yes"), copy()]))
  #expect(guide.current?.step == .quitOthers && guide.current?.others == ["Claude", "Claude Play"])
  guide.follow(try status([copy("Play", signedIn: "yes"), copy()]))
  #expect(guide.current?.step == .open && guide.current?.others == [])
  guide.follow(try status([copy(running: "yes")]))
  #expect(guide.current?.step == .signIn)
  // another Claude opened meanwhile could get the sign-in link
  guide.follow(try status(main: "yes", [copy(running: "yes")]))
  #expect(guide.current?.step == .quitOthers)
  guide.follow(try status(main: "yes", [copy(running: "yes", signedIn: "yes")]))
  #expect(guide.current?.step == .checkAccount)
  guide.confirm()
  #expect(guide.current == nil && guide.finished?.name == "Work")
  guide.dismissFinished()
  #expect(guide.finished == nil)
}

@MainActor @Test func A29_the_user_can_say_that_they_signed_in() throws {
  let guide = SignInGuide(memory: memory())
  let now = try status([copy(running: "yes")])
  guide.follow(now)
  guide.saysSignedIn()
  guide.follow(now)
  #expect(guide.current?.step == .checkAccount)
  // and that it's done, even if it is never detected
  guide.confirm()
  guide.follow(now)
  #expect(guide.current == nil)
}

@MainActor @Test func A30_the_router_makes_quitting_the_others_unnecessary() throws {
  func advice(_ signIn: String) throws -> SignInGuide.Current? {
    let guide = SignInGuide(memory: memory())
    guide.follow(try status(main: "yes", [copy(running: "yes")], router: router(signIn: signIn)))
    return guide.current
  }
  #expect(try advice("ask")?.step == .signIn && advice("ask")?.links == .choose)
  #expect(try advice("last")?.step == .signIn && advice("last")?.links == .stay)
  #expect(try advice("Claude Work")?.step == .signIn && advice("Claude Work")?.links == .arrive)
  // links always go to another one: only quitting it helps, and then the router asks
  #expect(try advice("Claude")?.step == .quitOthers && advice("Claude")?.links == .choose)
  // installed, but another app or Claude has the links
  let guide = SignInGuide(memory: memory())
  let without = router(signIn: "ask").replacingOccurrences(of: "\"links\":\"router\"", with: "\"links\":\"claude\"")
  guide.follow(try status(main: "yes", [copy(running: "yes")], router: without))
  #expect(guide.current?.step == .quitOthers && guide.current?.links == .arrive)
}

@MainActor @Test func A31_the_guide_stays_until_the_account_is_confirmed() throws {
  let memory = memory()
  let first = SignInGuide(memory: memory)
  first.follow(try status([copy(running: "yes")]))
  first.follow(try status([copy(running: "yes", signedIn: "yes")]))
  // the app is reopened before the user checked the account
  let second = SignInGuide(memory: memory)
  second.follow(try status([copy(running: "yes", signedIn: "yes")]))
  #expect(second.current?.step == .checkAccount)
  second.confirm()
  let third = SignInGuide(memory: memory)
  third.follow(try status([copy(running: "yes", signedIn: "yes")]))
  #expect(third.current == nil)
}

@MainActor @Test func A31_not_now_hides_it_until_it_is_asked_for() throws {
  let memory = memory()
  let guide = SignInGuide(memory: memory)
  let now = try status([copy(), copy("Studio")])
  guide.follow(now)
  guide.hide()
  #expect(guide.current?.copy.name == "Studio")
  guide.hide()
  guide.follow(now)
  #expect(guide.current == nil && guide.isWaiting("/Users/x/.claude-instances/work"))
  guide.show("/Users/x/.claude-instances/work")
  #expect(guide.current?.copy.name == "Work")
  // the next time the app is opened, it is back
  guide.hide()
  let next = SignInGuide(memory: memory)
  next.follow(now)
  #expect(next.current?.copy.name == "Work")
}

@MainActor @Test func A31_a_copy_made_again_without_its_data_is_guided_again() throws {
  let guide = SignInGuide(memory: memory())
  guide.follow(try status([copy(running: "yes", signedIn: "no")]))
  guide.saysSignedIn()
  guide.confirm()
  guide.follow(try status([]))
  guide.follow(try status([copy()]))
  #expect(guide.current?.step == .open)
}

@MainActor @Test func A32_watching_reads_the_state_without_the_sizes() async throws {
  let box = try Sandbox()
  let sized = copy(running: "no").replacingOccurrences(of: "\"dataExists\":true", with: "\"dataExists\":true,\"dataBytes\":5000000")
  try box.write(Sample.status(copies: [sized]), to: "sized.json")
  try box.write(Sample.status(copies: [copy(running: "yes")]), to: "plain.json")
  try box.script("status.sh", """
    print -r -- "$*" >> '\(box.folder.path)/calls'
    [[ " $* " == *" --sizes "* ]] && cat '\(box.folder.path)/sized.json' || cat '\(box.folder.path)/plain.json'
    """)
  let m = SetupModel(runner: box.runner, guide: SignInGuide(memory: memory()))
  await m.refresh()
  #expect(m.guide.current?.step == .open)
  await m.watch()
  #expect(box.calls == ["--json --sizes", "--json"])
  #expect(m.status?.copies.first?.running == .yes && m.status?.copies.first?.dataBytes == 5_000_000)
  #expect(m.guide.current?.step == .signIn)
  // a failure to look is not an answer: what was shown stays, and the next look may work
  try box.script("status.sh", "exit 1")
  await m.watch()
  #expect(m.status?.copies.first?.running == .yes && m.statusProblem == nil)
}

@Test func A33_a_claude_from_before_an_update_says_so() throws {
  let now = try status([copy(running: "yes", signedIn: "yes", reopen: true), copy("Studio", signedIn: "yes"), Sample.copy("Old")])
  #expect(now.copies.map(\.mustReopen) == [true, false, false])
  #expect(!now.claude.mustReopen)
  let main = Sample.status(main: "yes").replacingOccurrences(of: "\"running\":\"yes\"},", with: "\"running\":\"yes\",\"reopen\":true},")
  #expect(try Status(json: Data(main.utf8)).claude.mustReopen)
}
