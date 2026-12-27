import Foundation
@testable import SetupCore

// A temporary folder with stand-in scripts, removed when the test ends
final class Sandbox {
  let folder: URL
  var scripts: URL { folder.appending(path: "scripts") }
  var home: URL { folder.appending(path: "home") }

  init() throws {
    // Resolved as the scripts resolve it: on macOS the temporary folder is under a link (/var)
    let temporary = URL(filePath: realPath(FileManager.default.temporaryDirectory.path))
    folder = temporary.appending(path: "secundoh-test-\(UUID().uuidString)")
    for f in [scripts, home] { try FileManager.default.createDirectory(at: f, withIntermediateDirectories: true) }
  }

  deinit { try? FileManager.default.removeItem(at: folder) }

  func script(_ name: String, _ body: String) throws {
    try ("#!/bin/zsh\n" + body + "\n").write(to: scripts.appending(path: name), atomically: true, encoding: .utf8)
  }

  func write(_ text: String, to name: String) throws {
    try text.write(to: folder.appending(path: name), atomically: true, encoding: .utf8)
  }

  func read(_ name: String) -> String { (try? String(contentsOf: folder.appending(path: name), encoding: .utf8)) ?? "" }
  func exists(_ name: String) -> Bool { FileManager.default.fileExists(atPath: folder.appending(path: name).path) }

  var environment: [String: String] {
    ScriptRunner.environment(home: home.path, user: "tester", temporaryFolder: folder.path)
  }

  var runner: ScriptRunner { ScriptRunner(scripts: scripts, environment: environment) }

  // status.sh prints the file status.json, and notes each time it runs
  func standInStatus(_ json: String = Sample.status()) throws {
    try write(json, to: "status.json")
    try script("status.sh", "print -r -- status >> '\(folder.path)/calls'; cat '\(folder.path)/status.json'")
  }

  var calls: [String] { read("calls").split(separator: "\n").map(String.init) }
}

func realPath(_ path: String) -> String {
  guard let real = realpath(path, nil) else { return path }
  defer { free(real) }
  return String(cString: real)
}

// Answers of status.sh --json
enum Sample {
  static func copy(_ name: String = "Work", running: String = "no", update: String = "none", version: String = "0.5.0") -> String {
    """
    {"name":"\(name)","app":"/Users/x/Applications/Claude \(name).app","data":"/Users/x/.claude-instances/\(name.lowercased())",
     "dataExists":true,"badge":"C2","color":"#009E94","icon":true,"command":true,"version":"\(version)","update":"\(update)",
     "running":"\(running)"}
    """
  }

  static func router(installed: Bool = false, links: String = "claude", app: String = "", choices: String = "[]") -> String {
    """
    {"installed":\(installed),"running":\(installed),"links":"\(links)","linksApp":"\(app)",
     "signIn":"\(installed ? "ask" : "")","version":"\(installed ? "0.5.0" : "")","update":"\(installed ? "none" : "")",
     "signInChoices":\(choices)}
    """
  }

  static func status(format: Int = 1, claude: Bool = true, main: String = "no", copies: [String] = [], router: String = Sample.router()) -> String {
    """
    {"format":\(format),"version":"0.5.0","claude":{"installed":\(claude),"version":"\(claude ? "1.2.3" : "")","app":"/Applications/Claude.app",
     "data":"/Users/x/Library/Application Support/Claude","running":"\(main)"},
     "copies":[\(copies.joined(separator: ","))],"router":\(router)}
    """
  }
}
