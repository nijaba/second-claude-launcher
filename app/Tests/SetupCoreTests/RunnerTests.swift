import Foundation
import Testing
@testable import SetupCore

// How the app runs a script. Names start with an ID of docs/app-test-plan.md.

let awkward = ["two  words", "it's", "a\"b", "a;b", "$(touch pwned)", "`id`", "*", "", "-x", "é\\n"]

@Test func A1_arguments_arrive_unchanged() async throws {
  let box = try Sandbox()
  try box.script("show.sh", "for a in \"$@\"; do print -rn -- \"$a\"; print -n '\\0'; done")
  let result = try await box.runner.run(ScriptCall("show.sh", awkward))
  #expect(result.output == awkward.map { $0 + "\0" }.joined())
  #expect(!box.exists("home/pwned") && !box.exists("scripts/pwned"))
}

@Test func A1_each_action_runs_its_script() {
  #expect(Action.add(name: "Work", badge: "W", color: "#112233").call
    == ScriptCall("install.sh", ["--no-path-check", "--badge", "W", "--color", "#112233", "--", "Work"]))
  #expect(Action.remove(name: "Work").call == ScriptCall("uninstall.sh", ["--", "Work"]))
  // a name can't be taken for an option
  #expect(Action.remove(name: "--delete-data").call == ScriptCall("uninstall.sh", ["--", "--delete-data"]))
}

@Test func A2_only_the_listed_environment() async throws {
  let box = try Sandbox()
  let leaked = ["SCL_TEST_TOOLS", "ANTHROPIC_API_KEY", "CLAUDE_CONFIG_DIR"]
  for name in leaked { setenv(name, "leaked", 1) }
  defer { for name in leaked { unsetenv(name) } }
  try box.write("export FROM_ZSHENV=1", to: "home/.zshenv")
  try box.script("env.sh", "/usr/bin/env")
  let result = try await box.runner.run(ScriptCall("env.sh"))
  let names = Set(result.output.split(separator: "\n").compactMap { $0.split(separator: "=").first.map(String.init) })
  // what zsh and macOS add themselves
  let added: Set<String> = ["PWD", "OLDPWD", "SHLVL", "_", "__CF_USER_TEXT_ENCODING"]
  #expect(names.subtracting(added) == ["HOME", "USER", "LOGNAME", "TMPDIR", "LANG", "PATH"])
  #expect(result.output.contains("HOME=\(box.home.path)\n"))
  #expect(result.output.contains("PATH=/usr/bin:/bin:/usr/sbin:/sbin\n"))
}

@Test(.timeLimit(.minutes(1))) func A3_a_script_that_asks_gets_nothing() async throws {
  let box = try Sandbox()
  try box.script("ask.sh", "[[ -t 0 || -t 1 ]] && print terminal; read -r answer || print nothing; exit 3")
  let result = try await box.runner.run(ScriptCall("ask.sh"))
  #expect(result.output == "nothing\n")
  #expect(result.code == 3)
}

@Test(.timeLimit(.minutes(1))) func A4_a_lot_of_output_is_all_received() async throws {
  let box = try Sandbox()
  // more than a pipe holds, on both at once
  try box.script("loud.sh", "/usr/bin/yes out | head -100000 & /usr/bin/yes err | head -100000 >&2 & wait")
  let result = try await box.runner.run(ScriptCall("loud.sh"))
  #expect(result.output.utf8.count == 400_000)
  #expect(result.errors.utf8.count == 400_000)
}

@Test func A17_the_app_must_be_in_applications() {
  let home = "/Users/x"
  for good in ["/Applications/SecundOh.app", "/Users/x/Applications/SecundOh.app", "/Applications/Tools/SecundOh.app"] {
    #expect(Place.isFine(app: good, home: home), "\(good)")
  }
  for bad in ["/Users/x/Downloads/SecundOh.app", "/Volumes/SecundOh/SecundOh.app", "/ApplicationsOld/SecundOh.app",
              "/private/var/folders/ab/T/AppTranslocation/1-2/d/SecundOh.app", "/Users/y/Applications/SecundOh.app"] {
    #expect(!Place.isFine(app: bad, home: home), "\(bad)")
  }
}
