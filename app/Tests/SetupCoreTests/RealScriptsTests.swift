import Foundation
import Testing
@testable import SetupCore

// The repository's own scripts, with the stand-in tools of tests/helpers.zsh and a temporary home folder

@MainActor @Test func A20_add_and_remove_with_the_real_scripts() async throws {
  let repository = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
    .deletingLastPathComponent().deletingLastPathComponent()
  let box = try Sandbox()
  let make = Process()
  make.executableURL = URL(filePath: "/bin/zsh")
  make.arguments = ["-fc", "T=$1; source $2/tests/helpers.zsh; setup_env", "_", box.folder.path, repository.path]
  try make.run()
  make.waitUntilExit()
  // The stand-in osascript draws nothing: this one draws the icon with the real one, and leaves the rest as it was
  let osascript = box.folder.appending(path: "tools/osascript")
  let standIn = try String(contentsOf: osascript, encoding: .utf8)
  try standIn.replacingOccurrences(of: "dir=${0:A:h}\n", with: "dir=${0:A:h}\n[[ \" $* \" == *\"/icon.js \"* ]] && exec /usr/bin/osascript \"$@\"\n")
    .write(to: osascript, atomically: false, encoding: .utf8)

  // Only tests can add to the environment: the app has no way to
  var environment = box.environment
  environment["SCL_TEST_TOOLS"] = box.folder.appending(path: "tools").path
  let m = SetupModel(runner: ScriptRunner(scripts: repository, environment: environment))
  await m.refresh()
  #expect(m.statusProblem == nil && m.status?.copies.isEmpty == true)

  await m.perform(.add(name: "Work", badge: "W", color: "#112233"))
  #expect(m.report?.succeeded == true, "\(m.report?.message ?? "")")
  let copy = try #require(m.status?.copies.first)
  #expect(copy.name == "Work" && copy.badge == "W" && copy.color == "#112233" && copy.running == .no && copy.update == .none)
  #expect(copy.app == box.home.appending(path: "Applications/Claude Work.app").path)
  #expect(box.exists("home/Applications/Claude Work.app/Contents/Resources/AppIcon.icns"))

  try box.write("my chats", to: "home/.claude-instances/work/desktop/keep.txt")
  await m.perform(.add(name: "a b", badge: "W", color: "#112233"))
  #expect(m.report?.next == .fixInput && m.status?.copies.count == 1)
  await m.perform(.remove(name: "Work"))
  #expect(m.report?.succeeded == true && m.status?.copies.isEmpty == true)
  #expect(box.read("home/.claude-instances/work/desktop/keep.txt") == "my chats")

  // Its data, once the app is gone; then an app and its data together
  let kept = try #require(m.report?.keptData)
  #expect(kept.folder == box.home.appending(path: ".claude-instances/work").path)
  await m.perform(.remove(name: "Work", delete: DeleteData(folder: kept.folder, typed: "Work")))
  #expect(m.report?.succeeded == true && !box.exists("home/.claude-instances/work"), "\(m.report?.message ?? "")")
  await m.perform(.add(name: "Play", badge: "P", color: "#112233"))
  #expect(m.status?.copies.count == 1 && box.exists("home/.claude-instances/play"))
  let play = try #require(m.status?.copies.first)
  await m.perform(.remove(name: "Play", delete: DeleteData(folder: play.data, typed: "Play")))
  #expect(m.report?.succeeded == true && m.status?.copies.isEmpty == true && !box.exists("home/.claude-instances/play"))
}
