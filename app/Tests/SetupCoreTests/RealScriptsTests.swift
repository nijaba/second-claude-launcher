import Foundation
import Testing
@testable import SetupCore

// The repository's own scripts, with the stand-in tools of tests/helpers.zsh and a temporary home folder

@MainActor private func modelWithRealScripts(_ box: Sandbox) throws -> SetupModel {
  let repository = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
    .deletingLastPathComponent().deletingLastPathComponent()
  let make = Process()
  make.executableURL = URL(filePath: "/bin/zsh")
  make.arguments = ["-fc", "T=$1; source $2/tests/helpers.zsh; setup_env", "_", box.folder.path, repository.path]
  try make.run()
  make.waitUntilExit()
  // The stand-in osascript draws nothing: this one draws the icon and reads the picture with the real one, and leaves the rest as it was
  let osascript = box.folder.appending(path: "tools/osascript")
  let standIn = try String(contentsOf: osascript, encoding: .utf8)
  try standIn.replacingOccurrences(of: "dir=${0:A:h}\n", with: "dir=${0:A:h}\n[[ \" $* \" == *\"/\"(icon|picture)\".js \"* ]] && exec /usr/bin/osascript \"$@\"\n")
    .write(to: osascript, atomically: false, encoding: .utf8)

  // Only tests can add to the environment: the app has no way to
  var environment = box.environment
  environment["SCL_TEST_TOOLS"] = box.folder.appending(path: "tools").path
  return SetupModel(runner: ScriptRunner(scripts: repository, environment: environment))
}

@MainActor @Test func A20_add_and_remove_with_the_real_scripts() async throws {
  let box = try Sandbox()
  let m = try modelWithRealScripts(box)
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
  #expect(m.report?.message.contains(".sh") == false && m.report?.message.contains("Its data is kept in") == true)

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

@MainActor @Test func A12_an_edit_with_the_real_scripts_keeps_the_rest() async throws {
  let box = try Sandbox()
  let m = try modelWithRealScripts(box)
  await m.refresh()
  await m.perform(.add(name: "Work", badge: "W", color: "#112233"))
  try box.write("my chats", to: "home/.claude-instances/work/desktop/keep.txt")
  let icon = box.home.appending(path: "Applications/Claude Work.app/Contents/Resources/AppIcon.icns")
  let before = try Data(contentsOf: icon)

  var copy = try #require(m.status?.copies.first)
  var new = CopySettings(of: copy)
  new.badge = "Z9"
  await m.perform(.edit(copy, new))
  #expect(m.report?.succeeded == true, "\(m.report?.message ?? "")")
  copy = try #require(m.status?.copies.first)
  #expect(CopySettings(of: copy) == CopySettings(badge: "Z9", color: "#112233", icon: true, command: true))
  #expect(try Data(contentsOf: icon) != before)

  new.command = false
  await m.perform(.edit(copy, new))
  copy = try #require(m.status?.copies.first)
  #expect(CopySettings(of: copy) == new && !box.exists("home/.local/bin/claude-work"))

  // a wrong value changes nothing
  new.color = "red"
  await m.perform(.edit(copy, new))
  #expect(m.report?.next == .fixInput && m.status?.copies.first == copy)
  #expect(box.read("home/.claude-instances/work/desktop/keep.txt") == "my chats")
}

@MainActor @Test func A11_a_folder_with_files_with_the_real_scripts() async throws {
  let box = try Sandbox()
  let m = try modelWithRealScripts(box)
  await m.refresh()
  // an empty folder needs no question
  let empty = box.home.appending(path: "my empty data").path
  try FileManager.default.createDirectory(atPath: empty, withIntermediateDirectories: true)
  await m.perform(.add(name: "Play", badge: "P", color: "#112233", options: AddOptions(icon: false, command: false, folder: empty)))
  #expect(m.report?.succeeded == true, "\(m.report?.message ?? "")")
  let play = try #require(m.status?.copies.first)
  #expect(play.data == empty && !play.icon && !play.command && !box.exists("home/.local/bin/claude-play"))

  let folder = box.home.appending(path: "my old data").path
  try FileManager.default.createDirectory(atPath: folder, withIntermediateDirectories: true)
  try box.write("mine", to: "home/my old data/notes.txt")
  await m.perform(.add(name: "Work", badge: "W", color: "#112233", options: AddOptions(folder: folder)))
  let question = try #require(m.report?.question, "\(m.report?.message ?? "")")
  #expect(question.folder == folder && m.status?.copies.count == 1)
  await m.perform(question.accepted)
  #expect(m.report?.succeeded == true, "\(m.report?.message ?? "")")
  #expect(m.status?.copies.contains { $0.name == "Work" && $0.data == folder } == true)

  // the script never deletes a folder that had files, even with the name typed
  await m.perform(.remove(name: "Work", delete: DeleteData(folder: folder, typed: "Work")))
  #expect(box.read("home/my old data/notes.txt") == "mine")

  // the usual folder can have files too
  try FileManager.default.createDirectory(atPath: box.home.path + "/.claude-instances/studio", withIntermediateDirectories: true)
  try box.write("mine", to: "home/.claude-instances/studio/notes.txt")
  await m.perform(.add(name: "Studio", badge: "S", color: "#112233"))
  #expect(m.report?.question?.folder == box.home.path + "/.claude-instances/studio")
}

@MainActor @Test func A35_a_picture_with_the_real_scripts() async throws {
  let box = try Sandbox()
  let m = try modelWithRealScripts(box)
  await m.refresh()
  // A small red PNG
  let png = "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8DwHwAFBQIAX8jx0gAAAABJRU5ErkJggg=="
  let picture = box.home.appending(path: "my picture.png")
  try #require(Data(base64Encoded: png)).write(to: picture)
  await m.perform(.add(name: "Work", badge: "W", color: "#112233", options: AddOptions(base: .picture(picture.path))))
  #expect(m.report?.succeeded == true, "\(m.report?.message ?? "")")
  try FileManager.default.removeItem(at: picture)

  var copy = try #require(m.status?.copies.first)
  let kept = "home/Applications/Claude Work.app/Contents/Resources/Base.png"
  #expect(copy.base == .picture(copy.app + "/Contents/Resources/Base.png") && box.exists(kept))
  var new = CopySettings(of: copy)
  new.badge = "Z"
  await m.perform(.edit(copy, new))
  #expect(m.report?.succeeded == true && box.exists(kept), "\(m.report?.message ?? "")")
  copy = try #require(m.status?.copies.first)
  #expect(CopySettings(of: copy) == new)
  new.base = .claude
  await m.perform(.edit(copy, new))
  #expect(m.status?.copies.first?.base == .claude && !box.exists(kept))
}

@MainActor @Test func A36_another_folder_with_the_real_scripts() async throws {
  let box = try Sandbox()
  let m = try modelWithRealScripts(box)
  await m.refresh()
  await m.perform(.add(name: "Work", badge: "W", color: "#112233", options: AddOptions(icon: false)))
  try box.write("my chats", to: "home/.claude-instances/work/desktop/keep.txt")
  let folder = box.home.appending(path: "my old data").path
  try FileManager.default.createDirectory(atPath: folder, withIntermediateDirectories: true)
  try box.write("mine", to: "home/my old data/notes.txt")

  let copy = try #require(m.status?.copies.first)
  var new = CopySettings(of: copy)
  new.folder = folder
  await m.perform(.edit(copy, new))
  let question = try #require(m.report?.question, "\(m.report?.message ?? "")")
  #expect(question.folder == folder && m.status?.copies.first?.data == copy.data)
  await m.perform(question.accepted)
  #expect(m.report?.succeeded == true, "\(m.report?.message ?? "")")
  #expect(m.status?.copies.first?.data == folder && m.status?.copies.first?.badge == "W")
  #expect(m.report?.message.contains(copy.data) == true)
  #expect(box.read("home/.claude-instances/work/desktop/keep.txt") == "my chats" && box.read("home/my old data/notes.txt") == "mine")
}
