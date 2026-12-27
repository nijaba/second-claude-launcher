import Foundation

/// One run of a script: its file name, and its arguments as a list, never as a line of shell text.
public struct ScriptCall: Equatable, Sendable {
  public let script: String
  public let arguments: [String]

  public init(_ script: String, _ arguments: [String] = []) {
    self.script = script
    self.arguments = arguments
  }
}

public struct ScriptResult: Sendable {
  public let code: Int32
  public let output: String
  public let errors: String
}

/// Runs the scripts that ship in the app (docs/app-design.md, "How the app runs a script").
public struct ScriptRunner: Sendable {
  let scripts: URL
  let environment: [String: String]

  public init(scripts: URL, environment: [String: String]) {
    self.scripts = scripts
    self.environment = environment
  }

  /// All that a script gets: nothing of the app's own environment passes through.
  public static func environment(home: String, user: String, temporaryFolder: String) -> [String: String] {
    ["HOME": home, "USER": user, "LOGNAME": user, "TMPDIR": temporaryFolder, "LANG": "en_US.UTF-8",
     "PATH": "/usr/bin:/bin:/usr/sbin:/sbin"]
  }

  public func run(_ call: ScriptCall) async throws -> ScriptResult {
    try await withCheckedThrowingContinuation { continuation in
      DispatchQueue.global(qos: .userInitiated).async {
        continuation.resume(with: Result { try runAndWait(call) })
      }
    }
  }

  private func runAndWait(_ call: ScriptCall) throws -> ScriptResult {
    let process = Process(), output = Pipe(), errors = Pipe()
    process.executableURL = URL(filePath: "/bin/zsh")
    // -f: the user's ~/.zshenv could change how the script behaves
    process.arguments = ["-f", scripts.appending(path: call.script).path] + call.arguments
    process.environment = environment
    process.currentDirectoryURL = URL(filePath: "/")
    process.standardInput = FileHandle.nullDevice
    process.standardOutput = output
    process.standardError = errors
    try process.run()

    // Both are read at the same time: a script stops when a pipe is full
    let errorReader = Reader(errors.fileHandleForReading)
    let out = output.fileHandleForReading.readDataToEndOfFile()
    let err = errorReader.wait()
    process.waitUntilExit()
    return ScriptResult(code: process.terminationReason == .exit ? process.terminationStatus : -1,
                        output: String(decoding: out, as: UTF8.self), errors: String(decoding: err, as: UTF8.self))
  }
}

/// Reads a pipe to its end on another thread. wait() returns only after the data is written.
private final class Reader: @unchecked Sendable {
  private let done = DispatchSemaphore(value: 0)
  private var data = Data()

  init(_ handle: FileHandle) {
    Thread.detachNewThread { [self] in
      data = handle.readDataToEndOfFile()
      done.signal()
    }
  }

  func wait() -> Data {
    done.wait()
    return data
  }
}
