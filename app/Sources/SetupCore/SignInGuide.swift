import Foundation
import Observation

/// The first sign-in of a copy, step by step, until the user says that it has the right account (docs/design.md, D53).
/// It only follows the state and says what to do: the user quits, signs in and checks.
@MainActor @Observable public final class SignInGuide {
  public enum Step: Int, Sendable { case quitOthers, open, signIn, checkAccount }

  /// How the sign-in link gets back from the browser to the copy
  public enum Links: Sendable {
    case arrive
    /// The link router will ask
    case choose
    /// The link router gives it to the Claude used last
    case stay
  }

  public struct Current: Equatable, Sendable {
    public let copy: Status.Copy
    public let step: Step
    /// The other Claudes that run, or may run
    public let others: [String]
    public let links: Links
  }

  public private(set) var current: Current?
  /// The copy whose guide just ended, for the last tips
  public private(set) var finished: Status.Copy?

  // By data folder. The first two are kept when the app is closed.
  private var guided: [String] { didSet { keep(guided, "guidedFolders", oldValue) } }
  private var done: [String] { didSet { keep(done, "finishedFolders", oldValue) } }
  private var saidSignedIn: Set<String> = []
  private var hidden: Set<String> = []
  private var status: Status?
  private let memory: UserDefaults

  public init(memory: UserDefaults = .standard) {
    self.memory = memory
    guided = memory.stringArray(forKey: "guidedFolders") ?? []
    done = memory.stringArray(forKey: "finishedFolders") ?? []
  }

  func follow(_ status: Status) {
    self.status = status
    let folders = Set(status.copies.map(\.data))
    // A copy that is gone starts again if it is made again
    guided.removeAll { !folders.contains($0) }
    done.removeAll { !folders.contains($0) }
    saidSignedIn.formIntersection(folders)
    hidden.formIntersection(folders)
    guided += status.copies.filter { $0.signedIn == .no }.map(\.data).filter { !guided.contains($0) && !done.contains($0) }
    update()
  }

  /// For when the sign-in isn't detected
  public func saysSignedIn() {
    guard let current else { return }
    saidSignedIn.insert(current.copy.data)
    update()
  }

  /// The user checked that it is the right account
  public func confirm() {
    guard let copy = current?.copy else { return }
    guided.removeAll { $0 == copy.data }
    done.append(copy.data)
    finished = copy
    update()
  }

  public func dismissFinished() { finished = nil }

  /// Not now
  public func hide() {
    guard let current else { return }
    hidden.insert(current.copy.data)
    update()
  }

  public func show(_ folder: String) {
    // The one asked for, not another that also waits
    hidden.formUnion(guided)
    hidden.remove(folder)
    finished = nil
    update()
  }

  /// Whether that copy has a guide which isn't shown
  public func isWaiting(_ folder: String) -> Bool { guided.contains(folder) && current?.copy.data != folder }

  private func update() {
    current = status.flatMap { status in
      status.copies.first { guided.contains($0.data) && !hidden.contains($0.data) }.map { state(of: $0, in: status) }
    }
  }

  private func state(of copy: Status.Copy, in status: Status) -> Current {
    var others = status.copies.filter { $0.data != copy.data && $0.running != .no }.map { "Claude \($0.name)" }
    if status.claude.running != .no { others.insert("Claude", at: 0) }

    var mustQuit = true, links = Links.arrive
    let router = status.router
    if router.installed && router.running && router.links == .router {
      switch router.signIn.lowercased() {
      case "ask": (mustQuit, links) = (false, others.isEmpty ? .arrive : .choose)
      case "last": (mustQuit, links) = (false, others.isEmpty ? .arrive : .stay)
      case "claude \(copy.name)".lowercased(): mustQuit = false
      default: links = .choose    // always another Claude: with that one closed, the router asks
      }
    }

    let step: Step = if copy.signedIn == .yes || saidSignedIn.contains(copy.data) { .checkAccount }
      else if mustQuit && !others.isEmpty { .quitOthers }
      else if copy.running != .yes { .open }
      else { .signIn }
    return Current(copy: copy, step: step, others: others, links: links)
  }

  private func keep(_ folders: [String], _ key: String, _ old: [String]) {
    if folders != old { memory.set(folders, forKey: key) }
  }
}
