import CoreGraphics
import Foundation
import Testing
@testable import BordersCore
@testable import SetupCore

@Test func A38_the_list_of_marks() {
  let text = "52\tClaude Work\t#112233\nnonsense\n0\tClaude Zero\t#112233\n53\tClaude Play\tred\n54\tClaude Studio\t#7A3E9D\n"
  #expect(Mark.list(text) == [Mark(pid: 52, name: "Claude Work", color: 0x112233), Mark(pid: 54, name: "Claude Studio", color: 0x7A3E9D)])
  #expect(Mark.list("").isEmpty)
}

private func window(_ id: Int, pid: Int, layer: Int = 0, alpha: Double = 1, size: CGSize = CGSize(width: 800, height: 600)) -> OnScreen {
  OnScreen(id: id, pid: pid, layer: layer, alpha: alpha, bounds: CGRect(origin: CGPoint(x: 10, y: 20), size: size))
}

@Test func A39_which_windows_get_a_border() {
  let work = Mark(pid: 52, name: "Claude Work", color: 0x112233)
  // front to back
  let windows = [
    window(1, pid: 9), window(2, pid: 52), window(3, pid: 52, layer: 101), window(4, pid: 52, alpha: 0),
    window(5, pid: 52, size: CGSize(width: 90, height: 20)), window(6, pid: 50), window(7, pid: 52),
  ]
  let found = places(in: windows, marks: [work], borders: [:])
  #expect(found.map(\.window) == [2, 7])
  #expect(found.allSatisfy { $0.mark == work && $0.raise })
  #expect(places(in: windows, marks: [], borders: [:]).isEmpty)

  // 100 marks 2 and is just above it; 101 marks 7, and another window is between them
  let drawn = [window(1, pid: 9), window(100, pid: 77), window(2, pid: 52), window(101, pid: 77), window(6, pid: 50), window(7, pid: 52)]
  #expect(places(in: drawn, marks: [work], borders: [2: 100, 7: 101]).map(\.raise) == [false, true])
  // in full screen, Claude's own invisible title bar is between them
  let full = [window(100, pid: 77), window(8, pid: 52, alpha: 0), window(2, pid: 52)]
  #expect(places(in: full, marks: [work], borders: [2: 100]).map(\.raise) == [false])
}

@Test func A40_a_border_is_aimed_ahead_only_of_a_steady_move() {
  let size = CGSize(width: 800, height: 600)
  func at(_ x: Double, _ y: Double = 0) -> CGRect { CGRect(origin: CGPoint(x: x, y: y), size: size) }
  var f = Follower()
  #expect(f.aim(at: at(0), now: 0) == at(0))
  // 1000 points a second to the right: 8 ahead after 8 ms
  let ahead = f.aim(at: at(10), now: 0.010)
  #expect(abs(ahead.minX - 18) < 0.01 && ahead.minY == 0 && ahead.size == size)
  // seen again before macOS shows the next move: still aimed ahead
  #expect(abs(f.aim(at: at(10), now: 0.014).minX - 18) < 0.01)
  // it stopped
  #expect(f.aim(at: at(10), now: 0.030) == at(10))
  // a jump after a while isn't a speed
  #expect(f.aim(at: at(500), now: 1) == at(500))
  // a resize moves an edge, not the window
  let wider = CGRect(x: 490, y: 0, width: 810, height: 600)
  #expect(f.aim(at: wider, now: 1.010) == wider)
}

@Test func A41_a_replaced_or_missing_program() {
  var p = ProgramFile(id: 5)
  #expect(p.check(5) == .same)
  #expect(p.check(nil) == .same)
  #expect(p.check(5) == .same)
  #expect(p.check(nil) == .same)
  #expect(p.check(nil) == .gone)
  #expect(p.check(6) == .replaced)
}

@MainActor @Test func A42_the_switch_for_the_borders() async throws {
  func status(_ on: Bool, windOh: Bool = false) -> String {
    let s = Sample.status(copies: [Sample.copy()])
    return s.prefix(upTo: s.lastIndex(of: "}")!) + ",\"borders\":{\"on\":\(on),\"running\":\(on),\"windOh\":\(windOh)}}"
  }
  let box = try Sandbox()
  try box.standInStatus(status(false, windOh: true))
  try box.script("borders.sh", "print -r -- \"borders $*\" >> '\(box.folder.path)/calls'")
  let m = SetupModel(runner: box.runner)
  await m.refresh()
  #expect(m.status?.borders == Status.Borders(on: false, running: false, windOh: true))
  #expect(m.bordersNeedQuestion)
  try box.write(status(true), to: "status.json")
  #expect(await m.setBorders(true) == nil)
  #expect(m.status?.borders?.on == true && !m.bordersNeedQuestion)
  #expect(box.calls == ["status", "borders on", "status"])

  // what it says is shown, and the state is the one that was read
  try box.script("borders.sh", "print -u2 'It could not stop.'; exit 1")
  #expect(await m.setBorders(false)?.contains("It could not stop.") == true)
  #expect(m.status?.borders?.on == true && m.canChange)

  // an answer without them: no switch
  try box.standInStatus()
  await m.refresh()
  #expect(m.status != nil && m.status?.borders == nil && !m.bordersNeedQuestion)
}
