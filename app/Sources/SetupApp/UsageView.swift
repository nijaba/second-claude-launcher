import Charts
import SetupCore
import SwiftUI

/// Every Claude's plan usage, as each one recorded it on this Mac (docs/design.md, D66)
struct UsageView: View {
  let usage: UsageHistory
  @Environment(\.dismiss) private var dismiss
  @State private var range = Range.month
  @State private var isReading = true
  /// When it was last read: every graph ends there
  @State private var now = Date()

  enum Range: String, CaseIterable, Identifiable {
    case week = "7 days", month = "30 days", year = "1 year"
    var id: Self { self }
    var days: Double { switch self { case .week: 7; case .month: 30; case .year: 365 } }
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 14) {
      HStack {
        Text("Claude Usage").font(.title2).bold().accessibilityAddTraits(.isHeader)
        Spacer()
        Picker("Show", selection: $range) { ForEach(Range.allCases) { Text($0.rawValue) } }
          .pickerStyle(.segmented).labelsHidden().fixedSize().accessibilityLabel("How far back")
      }
      Text("How much of its plan's limits each account has used, as each Claude recorded it on this Mac. Claude does so now and then while it's open, so the figures can be old.")
        .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
      if let problem = usage.problem {
        Label(problem, systemImage: "exclamationmark.triangle").font(.callout).fixedSize(horizontal: false, vertical: true)
      }
      HStack(spacing: 16) {
        HStack(spacing: 5) { Capsule().fill(Color.weekly).frame(width: 16, height: 2); Text("Weekly limit") }
        HStack(spacing: 5) { Circle().fill(Color.fiveHours).frame(width: 6, height: 6); Text(range == .week ? "5-hour limit" : "5-hour limit, each day's highest") }
      }
      .font(.caption).foregroundStyle(.secondary).accessibilityHidden(true)
      ScrollView {
        VStack(alignment: .leading, spacing: 20) {
          ForEach(usage.claudes) { claude in
            if claude.accounts.isEmpty {
              VStack(alignment: .leading, spacing: 2) {
                Text(claude.name).font(.headline)
                Text(claude.unreadable ? unreadable : "It has recorded no usage yet.").font(.callout).foregroundStyle(.secondary)
              }
            }
            ForEach(claude.accounts) { account in
              AccountUsageView(name: account == claude.accounts.first ? claude.name : "\(claude.name), another account",
                               note: claude.unreadable && account == claude.accounts.first ? unreadable : nil,
                               account: account, now: now, days: range.days)
            }
          }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.trailing, 12)
      }
      HStack {
        Button("Refresh") { read() }.disabled(isReading)
        if isReading { ProgressView().controlSize(.small).accessibilityLabel("Reading") }
        Spacer()
        Button("Done") { dismiss() }.keyboardShortcut(.defaultAction)
      }
    }
    .padding(20)
    .frame(width: 540, height: 620)
    .onAppear { read() }
    // Escape closes it too
    .onExitCommand { dismiss() }
  }

  private let unreadable = "Its record couldn't be read. A Claude update may have changed it."

  private func read() {
    isReading = true
    Task {
      await usage.record()
      now = Date()
      isReading = false
    }
  }
}

private struct AccountUsageView: View {
  let name: String
  let note: String?
  let account: UsageHistory.Account
  let now: Date
  let days: Double
  @State private var pointed: Date?

  private var start: Date { now - days * 86400 }
  private var shown: [UsageHistory.Sample] { account.samples.filter { $0.at >= start } }
  private var dots: [UsageHistory.Sample] { (days > 7 ? account.dailyPeaks() : account.samples).filter { $0.at >= start && $0.fiveHour != nil } }
  /// The record nearest to the pointer
  private var picked: UsageHistory.Sample? {
    pointed.flatMap { at in shown.min { abs($0.at.timeIntervalSince(at)) < abs($1.at.timeIntervalSince(at)) } }
  }
  private var top: Int { max(100, shown.flatMap { [$0.week, $0.fiveHour] }.compactMap { $0 }.max() ?? 0) }

  var body: some View {
    let shown = shown, picked = picked
    VStack(alignment: .leading, spacing: 4) {
      Text(name).font(.headline)
      Text(picked.map(words) ?? latest).font(.callout).monospacedDigit().foregroundStyle(.secondary)
      if let note { Text(note).font(.callout).foregroundStyle(.secondary) }
      if shown.isEmpty {
        Text("Nothing recorded in this period.").font(.callout).foregroundStyle(.secondary)
      } else {
        Chart {
          ForEach(Array(account.weekLines.enumerated()), id: \.offset) { number, line in
            let line = line.filter { $0.at >= start }
            ForEach(line, id: \.at) { sample in
              LineMark(x: .value("Time", sample.at), y: .value("Weekly limit", sample.week ?? 0), series: .value("Line", number))
                .foregroundStyle(Color.weekly).lineStyle(StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
              // A line of one record would not be seen
              if line.count == 1 {
                PointMark(x: .value("Time", sample.at), y: .value("Weekly limit", sample.week ?? 0)).foregroundStyle(Color.weekly).symbolSize(16)
              }
            }
          }
          ForEach(dots, id: \.at) { sample in
            PointMark(x: .value("Time", sample.at), y: .value("5-hour limit", sample.fiveHour ?? 0)).foregroundStyle(Color.fiveHours).symbolSize(20)
          }
          if let picked { RuleMark(x: .value("Time", picked.at)).foregroundStyle(Color.secondary).lineStyle(StrokeStyle(lineWidth: 1)) }
        }
        .chartXScale(domain: start...now)
        .chartYScale(domain: 0...top)
        .chartXAxis { AxisMarks(preset: .aligned) }
        .chartYAxis {
          AxisMarks(values: [0, 50, 100]) { value in
            AxisGridLine()
            AxisValueLabel { Text("\(value.as(Int.self) ?? 0)%") }
          }
        }
        .chartXSelection(value: $pointed)
        .chartLegend(.hidden)
        .frame(height: 100)
        // Room for half of the first date
        .padding(.leading, 22)
        .onContinuousHover { if case .ended = $0 { pointed = nil } }
        .accessibilityLabel("Usage of \(name) over \(Int(days)) days")
      }
    }
  }

  private var latest: String {
    guard let last = account.latest(now: now) else { return "" }
    let when = now.timeIntervalSince(last.at) < 60 ? "just now" : last.at.formatted(.relative(presentation: .numeric))
    return figures(last.week, last.fiveHour, missing: "no recent figure") + " · recorded \(when)"
  }

  private func words(_ sample: UsageHistory.Sample) -> String {
    sample.at.formatted(date: .abbreviated, time: .shortened) + " · " + figures(sample.week, sample.fiveHour, missing: "not recorded")
  }

  private func figures(_ week: Int?, _ fiveHour: Int?, missing: String) -> String {
    "Weekly: " + (week.map { "\($0)%" } ?? missing) + " · 5-hour: " + (fiveHour.map { "\($0)%" } ?? missing)
  }
}

private extension Color {
  static let weekly = pair(light: 0x257DE0, dark: 0x338CED), fiveHours = pair(light: 0xF47230, dark: 0xE76624)

  static func pair(light: Int, dark: Int) -> Color {
    Color(nsColor: NSColor(name: nil) { look in
      let hex = look.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? dark : light
      return NSColor(srgbRed: Double(hex >> 16) / 255, green: Double(hex >> 8 & 255) / 255, blue: Double(hex & 255) / 255, alpha: 1)
    })
  }
}
