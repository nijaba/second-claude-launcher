import CryptoKit
import Foundation
import Observation

/// The plan usage that each Claude recorded on this Mac (docs/design.md, D66). It is read from Claude's own files, with no
/// sign-in, and copied here so that it goes back further than Claude's 30 days.
@MainActor @Observable public final class UsageHistory {
  public struct Sample: Codable, Equatable, Sendable {
    /// Seconds since 1970
    let time: Int
    /// Tells accounts apart, without their ID
    let account: String
    /// Percentages
    public let fiveHour, week: Int?
    public var at: Date { Date(timeIntervalSince1970: Double(time)) }
  }

  public struct Account: Equatable, Sendable {
    /// Oldest first, never empty
    public let samples: [Sample]

    /// The last figures, without one whose limit has started again since
    public func latest(now: Date) -> (at: Date, fiveHour: Int?, week: Int?)? {
      samples.last.map { last in
        let age = now.timeIntervalSince(last.at)
        return (last.at, age <= 5 * 3600 ? last.fiveHour : nil, age <= 7 * 86400 ? last.week : nil)
      }
    }

    /// The weekly limit, cut where nothing was recorded for a day and where the limit started again
    public var weekLines: [[Sample]] {
      var lines: [[Sample]] = []
      for sample in samples {
        guard let week = sample.week else { continue }
        if let last = lines.last?.last, sample.time - last.time <= 86400, week >= last.week ?? 0 {
          lines[lines.count - 1].append(sample)
        } else {
          lines.append([sample])
        }
      }
      return lines
    }

    /// Each day's record with the highest 5-hour figure
    public func dailyPeaks(calendar: Calendar = .current) -> [Sample] {
      Dictionary(grouping: samples.filter { $0.fiveHour != nil }) { calendar.startOfDay(for: $0.at) }
        .compactMap { $0.value.max { $0.fiveHour! < $1.fiveHour! } }
        .sorted { $0.time < $1.time }
    }
  }

  public struct Claude: Identifiable, Equatable, Sendable {
    /// Its data folder
    public let id, name: String
    /// The one it used last. nil if it recorded nothing.
    public let account: Account?
    /// It has a record that SecundOh can't read
    public let unreadable: Bool
  }

  /// The main one first, as in the window's list
  public private(set) var claudes: [Claude] = []
  /// Why it couldn't look or save, or nil
  public private(set) var problem: String?

  private struct Saved: Codable {
    var format = 1
    var updated: Date?
    /// For each data folder, oldest first
    var claudes: [String: [Sample]] = [:]
  }

  private let runner: ScriptRunner
  private let file: URL?
  /// When the record of each listed Claude had changed, as it was last read. nil if there was none.
  private var seen: [String: Date?] = [:]

  /// Without a file, nothing is saved
  public init(runner: ScriptRunner, file: URL?) {
    self.runner = runner
    self.file = file
  }

  public static func file(home: String) -> URL { URL(filePath: home + "/Library/Application Support/SecundOh/usage.json") }

  /// Once a day
  public func recordIfDue(now: Date = Date()) async {
    // One that can't be read is never written again, so there is nothing to do
    guard let file, let saved = try? Self.load(file) else { return }
    if let last = saved.updated, last <= now, now < last + 86400 { return }
    await record(now: now)
  }

  /// Reads the records again if one has changed. Else it only looks at their dates.
  public func recordIfChanged(now: Date = Date()) async {
    if seen.isEmpty || seen.contains(where: { Self.changed($0.key) != $0.value }) { await record(now: now) }
  }

  /// The Claudes whose account has used most of its weekly limit, each once until that limit has started again (D67)
  public func warnings(now: Date = Date(), memory: UserDefaults = .standard) -> [Notice] {
    claudes.compactMap { claude in
      guard let samples = claude.account?.samples.filter({ $0.week != nil }), let last = samples.last, let week = last.week,
            week >= 80, now.timeIntervalSince(last.at) < 86400 else { return nil }
      let subject = Self.code("\(claude.id) \(last.account)")
      if let given = Notice.given(.limit, subject, memory: memory).flatMap({ Int($0) }), last.time - given < 7 * 86400,
         !samples.contains(where: { $0.time > given && $0.week! < 80 }) { return nil }
      let ago = RelativeDateTimeFormatter()
      ago.locale = Locale(identifier: "en_US")
      return Notice(kind: .limit, title: "\(claude.name) has used \(week)% of its weekly limit",
                    body: "Recorded \(ago.localizedString(for: last.at, relativeTo: now)). It may be higher now.",
                    id: String(last.time), subject: subject)
    }
  }

  /// Reads what the Claudes recorded, and saves what is new
  public func record(now: Date = Date()) async {
    do {
      let result = try await runner.run(ScriptCall("status.sh", ["--json"]))
      guard result.code == 0 else {
        problem = result.errors.isEmpty ? "It ended with code \(result.code)." : ForWindow.words(result.errors)
        return
      }
      record(try Status(json: Data(result.output.utf8)), now: now)
    } catch is DecodingError {
      problem = "The list of your Claudes couldn't be read."
    } catch {
      problem = error.localizedDescription
    }
  }

  func record(_ status: Status, now: Date = Date()) {
    problem = nil
    var saved = Saved(), canSave = file != nil
    if let file {
      do { saved = try Self.load(file) } catch {
        canSave = false
        problem = "The saved history couldn't be read, so it was left as it is. Below is what your Claudes still have."
      }
    }
    // Data that was deleted takes its history with it
    saved.claudes = saved.claudes.filter { FileManager.default.fileExists(atPath: $0.key) }

    let listed = [(folder: status.claude.data, name: "Claude")]
      + status.copies.map { (folder: $0.data + "/desktop", name: "Claude \($0.name)") }
    // Before they are read: a change meanwhile is seen the next time
    seen = Dictionary(listed.map { ($0.folder, Self.changed($0.folder)) }) { first, _ in first }
    var unreadable = Set<String>()
    for (folder, _) in listed {
      let found = Self.recorded(in: folder, now: now)
      if found == nil { unreadable.insert(folder) }
      let all = Self.merged(saved.claudes[folder] ?? [], found ?? [], now: now)
      saved.claudes[folder] = all.isEmpty ? nil : all
    }
    let used = listed.compactMap { saved.claudes[$0.folder]?.last?.account }
    claudes = listed.map { folder, name in
      let account = saved.claudes[folder]?.last?.account
      // What the others recorded for it too, unless one uses it now: that may be someone else in the same organization
      let from = used.count { $0 == account } == 1 ? listed.map(\.folder) : [folder]
      let samples = Self.merged([], from.flatMap { saved.claudes[$0] ?? [] }, now: now).filter { $0.account == account }
      return Claude(id: folder, name: name, account: samples.isEmpty ? nil : Account(samples: samples), unreadable: unreadable.contains(folder))
    }
    saved.updated = now
    guard canSave, let file else { return }
    do { try Self.save(saved, to: file) } catch { problem = "The history couldn't be saved: \(error.localizedDescription)" }
  }

  // MARK: Claude's file

  private static func path(_ folder: String) -> String { folder + "/plan-usage-history.json" }

  private static func changed(_ folder: String) -> Date? {
    (try? FileManager.default.attributesOfItem(atPath: path(folder)))?[.modificationDate] as? Date
  }

  /// nil if there is one that can't be read
  private static func recorded(in folder: String, now: Date) -> [Sample]? {
    let path = path(folder)
    guard let facts = try? FileManager.default.attributesOfItem(atPath: path) else { return [] }
    // Claude's is some kilobytes
    guard facts[.type] as? FileAttributeType == .typeRegular, (facts[.size] as? Int ?? .max) < 10_000_000,
          let data = FileManager.default.contents(atPath: path),
          let whole = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
          let list = whole["samples"] as? [Any] else { return nil }
    let known = list.compactMap { one -> (t: Double, org: String, u: [String: Any])? in
      guard let one = one as? [String: Any], let t = one["t"] as? Double, let u = one["u"] as? [String: Any] else { return nil }
      return (t / 1000, one["org"] as? String ?? "", u)
    }
    guard list.isEmpty || !known.isEmpty else { return nil }
    func percent(_ value: Any?) -> Int? { (value as? Double).flatMap { (0...1000).contains($0) ? Int($0.rounded()) : nil } }
    return known.compactMap { one in
      let sample = (fiveHour: percent(one.u["fh"]), week: percent(one.u["sd"]))
      guard one.t > 0, one.t <= now.timeIntervalSince1970 + 60, sample.fiveHour != nil || sample.week != nil else { return nil }
      return Sample(time: Int(one.t), account: code(one.org), fiveHour: sample.fiveHour, week: sample.week)
    }
  }

  private static func code(_ id: String) -> String {
    SHA256.hash(data: Data(id.utf8)).prefix(8).map { String(format: "%02x", $0) }.joined()
  }

  // MARK: The history

  /// Both, each record once, for a year
  private static func merged(_ old: [Sample], _ new: [Sample], now: Date) -> [Sample] {
    var seen = Set<String>()
    return (old + new)
      .filter { now.timeIntervalSince($0.at) <= 365 * 86400 && seen.insert("\($0.time) \($0.account)").inserted }
      .sorted { ($0.time, $0.account) < ($1.time, $1.account) }
  }

  // MARK: The saved file

  private struct UnknownFormat: Error {}

  /// An empty one if there is none yet
  private static func load(_ file: URL) throws -> Saved {
    guard FileManager.default.fileExists(atPath: file.path) else { return Saved() }
    let saved = try JSONDecoder().decode(Saved.self, from: Data(contentsOf: file))
    guard saved.format == 1 else { throw UnknownFormat() }
    return saved
  }

  /// Whole or not at all, and never open to other users of this Mac, even for a moment
  private static func save(_ saved: Saved, to file: URL) throws {
    let disk = FileManager.default, folder = file.deletingLastPathComponent()
    try disk.createDirectory(at: folder, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
    let encoder = JSONEncoder()
    encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
    let new = folder.appending(path: ".usage-\(UUID().uuidString)")
    defer { try? disk.removeItem(at: new) }
    guard disk.createFile(atPath: new.path, contents: try encoder.encode(saved), attributes: [.posixPermissions: 0o600]) else {
      throw CocoaError(.fileWriteUnknown)
    }
    guard rename(new.path, file.path) == 0 else { throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO) }
  }
}
