import AppKit
import SwiftUI

private let statisticsCardCornerRadius: CGFloat = 18

public struct StatisticsWindow: View {
  @Environment(\.colorScheme) private var colorScheme
  @State private var summary: UsageStatsSummary?
  @State private var isLoading = false
  @State private var errorMessage: String?

  private let contentSpacing: CGFloat = 16
  private let contentPadding: CGFloat = 20
  private let topSectionHeight: CGFloat = 396

  public init() {}

  public var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: contentSpacing) {
        header

        if isLoading && summary == nil {
          loadingCard
        } else if let errorMessage {
          errorCard(errorMessage)
        } else if let summary {
          topSection(summary)
          rankingGrid(summary)
          hourlyCard(summary)
          footer(summary)
        } else {
          emptyCard
        }
      }
      .padding(contentPadding)
    }
    .background(windowBackground)
    .task {
      await loadSummary()
    }
    .onReceive(NotificationCenter.default.publisher(for: NSWindow.didBecomeKeyNotification)) { notification in
      guard let window = notification.object as? NSWindow,
        window.identifier?.rawValue == "statistics"
      else { return }
      Task {
        await loadSummary()
      }
    }
  }

  private var header: some View {
    HStack {
      Text("使用概览")
        .font(.system(size: 46, weight: .bold))
        .foregroundStyle(statisticsPrimaryTextColor(for: colorScheme))
        .padding(.vertical, 10)

      Spacer()
    }
  }

  private var loadingCard: some View {
    StatsCard(title: "正在加载") {
      HStack(spacing: 10) {
        ProgressView()
        Text("请稍候")
          .foregroundStyle(statisticsSecondaryTextColor(for: colorScheme))
      }
      .frame(maxWidth: .infinity, alignment: .leading)
    }
  }

  private func errorCard(_ message: String) -> some View {
    StatsCard(title: "加载失败") {
      Text(message)
        .font(.system(size: 13, weight: .medium))
        .foregroundStyle(statisticsSecondaryTextColor(for: colorScheme))
        .frame(maxWidth: .infinity, alignment: .leading)
    }
  }

  private var emptyCard: some View {
    StatsCard(title: "暂无数据") {
      Text("复制、粘贴、搜索或打开窗口后，这里会自动出现统计卡片。")
        .font(.system(size: 13, weight: .medium))
        .foregroundStyle(statisticsSecondaryTextColor(for: colorScheme))
        .frame(maxWidth: .infinity, alignment: .leading)
    }
  }

  private func overviewGrid(_ summary: UsageStatsSummary) -> some View {
    VStack(spacing: contentSpacing) {
      HStack(spacing: contentSpacing) {
        MetricCard(colorScheme: colorScheme, title: "累计复制", value: formatCount(summary.copyCount))
        MetricCard(
          colorScheme: colorScheme, title: "累计粘贴", value: formatCount(summary.pasteCount))
      }
      .frame(maxHeight: .infinity)

      HStack(spacing: contentSpacing) {
        MetricCard(
          colorScheme: colorScheme, title: "激活应用", value: formatCount(summary.windowOpenCount))
        MetricCard(
          colorScheme: colorScheme, title: "活跃天数", value: formatDays(summary.activeDaysCount))
      }
      .frame(maxHeight: .infinity)

      HStack(spacing: contentSpacing) {
        MetricCard(
          colorScheme: colorScheme, title: "累计搜索", value: formatCount(summary.searchCount))
        MetricCard(
          colorScheme: colorScheme, title: "最忙的一天",
          value: formatPeakDay(summary.peakActivityDay))
      }
      .frame(maxHeight: .infinity)
    }
  }

  private func topSection(_ summary: UsageStatsSummary) -> some View {
    GeometryReader { proxy in
      let spacing = contentSpacing
      let leftWidth = max((proxy.size.width - spacing) * (2.0 / 3.0), 0)
      let rightWidth = max((proxy.size.width - spacing) * (1.0 / 3.0), 0)

      HStack(alignment: .top, spacing: spacing) {
        overviewGrid(summary)
          .frame(width: leftWidth, height: topSectionHeight, alignment: .topLeading)

        StatsCard(title: "复制内容类型") {
          CopyTypeDistributionPieCard(
            items: completeCopyTypeDistribution(from: summary.copyTypeDistribution),
            colorScheme: colorScheme,
            displayName: displayContentType
          )
        }
        .frame(width: rightWidth, height: topSectionHeight, alignment: .top)
      }
    }
    .frame(height: topSectionHeight)
  }

  private func rankingGrid(_ summary: UsageStatsSummary) -> some View {
    HStack(alignment: .top, spacing: contentSpacing) {
      StatsCard(title: "常用复制来源") {
        AppTopChart(items: summary.copySourceAppsTop10, colorScheme: colorScheme)
      }
      .frame(maxWidth: .infinity, alignment: .top)

      StatsCard(title: "常用粘贴目标") {
        AppTopChart(items: summary.pasteTargetAppsTop10, colorScheme: colorScheme)
      }
      .frame(maxWidth: .infinity, alignment: .top)
    }
  }

  private func hourlyCard(_ summary: UsageStatsSummary) -> some View {
    StatsCard(title: "活跃时段分布") {
      HourlyActivityChart(items: summary.hourlyActivity, colorScheme: colorScheme)
    }
  }

  private var windowBackground: some View {
    statisticsWindowBackgroundColor(for: colorScheme)
      .ignoresSafeArea()
  }

  private func footer(_ summary: UsageStatsSummary) -> some View {
    HStack {
      Spacer()
      Text(statisticsStartText(summary.firstRecordedAt))
        .font(.system(size: 11, weight: .regular))
        .foregroundStyle(statisticsTertiaryTextColor(for: colorScheme))
      Spacer()
    }
    .frame(height: 56, alignment: .center)
  }

  private func loadSummary() async {
    guard !isLoading else { return }

    isLoading = true
    errorMessage = nil

    do {
      let loaded = try await Services.shared.usageStatsStorageService.cumulativeSummary()
      await MainActor.run {
        summary = loaded
        isLoading = false
      }
    } catch {
      await MainActor.run {
        errorMessage = "读取使用概览失败：\(error.localizedDescription)"
        isLoading = false
      }
    }
  }

  private func formatNumber(_ value: Int) -> String {
    value.formatted(.number.grouping(.automatic))
  }

  private func formatCount(_ value: Int) -> String {
    "\(formatNumber(value)) 次"
  }

  private func formatDays(_ value: Int) -> String {
    "\(formatNumber(value)) 天"
  }

  private func formatPeakDay(_ peakDay: UsagePeakDay?) -> String {
    guard let peakDay else { return "-" }
    return peakDay.dayKey
  }

  private func statisticsStartText(_ date: Date?) -> String {
    guard let date else { return "还没有统计记录" }
    return "统计记录始于 \(date.formatted(date: .long, time: .omitted))"
  }

  private func displayContentType(_ type: ClipRecordType) -> String {
    switch type {
    case .text: return "文本"
    case .image: return "图片"
    case .files: return "文件"
    case .richText: return "富文本"
    case .color: return "颜色"
    case .link: return "链接"
    }
  }

  private func completeCopyTypeDistribution(from items: [UsageContentTypeStat])
    -> [UsageContentTypeStat]
  {
    let countsByType = Dictionary(uniqueKeysWithValues: items.map { ($0.contentType, $0.count) })
    let orderedTypes: [ClipRecordType] = [.text, .image, .files, .richText, .color, .link]

    return orderedTypes.map { type in
      UsageContentTypeStat(contentType: type, count: countsByType[type] ?? 0)
    }
  }
}

private struct StatsCard<Content: View>: View {
  @Environment(\.colorScheme) private var colorScheme
  let title: String
  @ViewBuilder let content: Content

  init(
    title: String,
    @ViewBuilder content: () -> Content
  ) {
    self.title = title
    self.content = content()
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 14) {
      Text(title)
        .font(.system(size: 16, weight: .semibold))
        .foregroundStyle(statisticsPrimaryTextColor(for: colorScheme))

      content
    }
    .padding(16)
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    .background(statisticsCardBackgroundColor(for: colorScheme))
    .clipShape(.rect(cornerRadius: statisticsCardCornerRadius))
    .overlay {
      RoundedRectangle(cornerRadius: statisticsCardCornerRadius, style: .continuous)
        .strokeBorder(
          statisticsPrimaryTextColor(for: colorScheme).opacity(colorScheme == .dark ? 0.14 : 0.08),
          lineWidth: 1
        )
    }
  }
}

private struct MetricCard: View {
  let colorScheme: ColorScheme
  let title: String
  let value: String

  var body: some View {
    StatsCard(title: title) {
      Text(value)
        .font(.system(size: 36, weight: .bold, design: .rounded))
        .foregroundStyle(statisticsPrimaryTextColor(for: colorScheme))
        .frame(maxWidth: .infinity, alignment: .leading)
    }
  }
}

private struct CopyTypeDistributionPieCard: View {
  let items: [UsageContentTypeStat]
  let colorScheme: ColorScheme
  let displayName: (ClipRecordType) -> String

  var body: some View {
    VStack(alignment: .leading, spacing: 14) {
      ZStack {
        PieChartView(items: items, colorScheme: colorScheme)
          .frame(width: 180, height: 180)
      }
      .frame(maxWidth: .infinity, alignment: .center)

      VStack(alignment: .leading, spacing: 10) {
        ForEach(Array(items.enumerated()), id: \.offset) { index, item in
          HStack(spacing: 10) {
            Circle()
              .fill(pieColor(for: index, colorScheme: colorScheme))
              .frame(width: 10, height: 10)

            Text(displayName(item.contentType))
              .font(.system(size: 12, weight: .semibold))
              .foregroundStyle(statisticsPrimaryTextColor(for: colorScheme))

            Spacer()

            Text(item.count.formatted(.number.grouping(.automatic)))
              .font(.system(size: 12, weight: .medium))
              .foregroundStyle(statisticsSecondaryTextColor(for: colorScheme))
          }
        }
      }
      .frame(maxWidth: .infinity, alignment: .leading)
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
  }
}

private struct PieChartView: View {
  let items: [UsageContentTypeStat]
  let colorScheme: ColorScheme

  var body: some View {
    let total = max(items.reduce(0) { $0 + $1.count }, 1)

    ZStack {
      ForEach(Array(items.enumerated()), id: \.offset) { index, item in
        PieSlice(
          startAngle: startAngle(for: index, total: total),
          endAngle: endAngle(for: index, total: total)
        )
        .fill(pieColor(for: index, colorScheme: colorScheme))
      }

      Circle()
        .fill(statisticsCardBackgroundColor(for: colorScheme))
        .frame(width: 84, height: 84)
    }
  }

  private func startAngle(for index: Int, total: Int) -> Angle {
    let previous = items.prefix(index).reduce(0) { $0 + $1.count }
    return .degrees((Double(previous) / Double(total)) * 360 - 90)
  }

  private func endAngle(for index: Int, total: Int) -> Angle {
    let current = items.prefix(index + 1).reduce(0) { $0 + $1.count }
    return .degrees((Double(current) / Double(total)) * 360 - 90)
  }
}

private struct PieSlice: Shape {
  let startAngle: Angle
  let endAngle: Angle

  func path(in rect: CGRect) -> Path {
    var path = Path()
    let center = CGPoint(x: rect.midX, y: rect.midY)
    let radius = min(rect.width, rect.height) / 2

    path.move(to: center)
    path.addArc(
      center: center,
      radius: radius,
      startAngle: startAngle,
      endAngle: endAngle,
      clockwise: false
    )
    path.closeSubpath()
    return path
  }
}

private struct AppTopChart: View {
  let items: [UsageAppStat]
  let colorScheme: ColorScheme

  var body: some View {
    if items.isEmpty {
      Text("暂无数据")
        .font(.system(size: 13, weight: .medium))
        .foregroundStyle(statisticsSecondaryTextColor(for: colorScheme))
        .frame(maxWidth: .infinity, alignment: .leading)
    } else {
      let maxCount = max(items.map(\.count).max() ?? 0, 1)

      VStack(alignment: .leading, spacing: 12) {
        HStack(alignment: .bottom, spacing: 10) {
          ForEach(Array(items.enumerated()), id: \.offset) { index, item in
            VStack(spacing: 8) {
              AppIconView(
                appName: item.appName,
                bundleId: item.bundleId,
                colorScheme: colorScheme
              )

              RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(statisticsPrimaryTextColor(for: colorScheme))
                .frame(height: barHeight(for: item.count, maxCount: maxCount))

              Text(item.appName)
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(statisticsPrimaryTextColor(for: colorScheme))
                .lineLimit(1)

              Text(item.count.formatted(.number.grouping(.automatic)))
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(statisticsSecondaryTextColor(for: colorScheme))
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
          }
        }
        .frame(height: 208, alignment: .bottom)
      }
    }
  }

  private func barHeight(for count: Int, maxCount: Int) -> CGFloat {
    guard count > 0 else { return 12 }
    let ratio = CGFloat(count) / CGFloat(maxCount)
    return max(12, ratio * 104)
  }
}

private struct AppIconView: View {
  let appName: String
  let bundleId: String?
  let colorScheme: ColorScheme

  var body: some View {
    Group {
      if let icon = appIcon {
        Image(nsImage: icon)
          .resizable()
          .interpolation(.high)
          .scaledToFit()
      } else {
        Text(fallbackLetter)
          .font(.system(size: 13, weight: .bold, design: .rounded))
          .foregroundStyle(statisticsPrimaryTextColor(for: colorScheme))
          .frame(maxWidth: .infinity, maxHeight: .infinity)
          .background(
            statisticsPrimaryTextColor(for: colorScheme).opacity(colorScheme == .dark ? 0.12 : 0.08)
          )
      }
    }
    .frame(width: 28, height: 28)
  }

  private var appIcon: NSImage? {
    guard let bundleId, !bundleId.isEmpty else { return nil }
    return AppIconProvider.icon(forBundleId: bundleId)
  }

  private var fallbackLetter: String {
    let trimmed = appName.trimmingCharacters(in: .whitespacesAndNewlines)
    return String(trimmed.first ?? Character("?")).uppercased()
  }
}
private struct HourlyActivityChart: View {
  let items: [UsageHourStat]
  let colorScheme: ColorScheme

  var body: some View {
    let maxCount = max(items.map(\.count).max() ?? 0, 1)

    if items.isEmpty {
      Text("暂无数据")
        .font(.system(size: 13, weight: .medium))
        .foregroundStyle(statisticsSecondaryTextColor(for: colorScheme))
        .frame(maxWidth: .infinity, alignment: .leading)
    } else {
      VStack(alignment: .leading, spacing: 12) {
        HStack(alignment: .bottom, spacing: 6) {
          ForEach(items, id: \.hour) { item in
            VStack(spacing: 6) {
              RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(statisticsPrimaryTextColor(for: colorScheme))
                .frame(height: barHeight(for: item.count, maxCount: maxCount))

              Text(String(format: "%02d", item.hour))
                .font(.system(size: 9, weight: .medium))
                .foregroundStyle(statisticsSecondaryTextColor(for: colorScheme))
            }
            .frame(maxWidth: .infinity, alignment: .bottom)
          }
        }
        .frame(height: 156, alignment: .bottom)
      }
    }
  }

  private func barHeight(for count: Int, maxCount: Int) -> CGFloat {
    guard count > 0 else { return 8 }
    let ratio = CGFloat(count) / CGFloat(maxCount)
    return max(8, ratio * 124)
  }
}

private func statisticsWindowBackgroundColor(for colorScheme: ColorScheme) -> Color {
  colorScheme == .dark ? Color(hex: 0x191918) : Color(hex: 0xE8E9E8)
}

private func statisticsCardBackgroundColor(for colorScheme: ColorScheme) -> Color {
  colorScheme == .dark ? Color(hex: 0x000000) : Color(hex: 0xFEFEFD)
}

private func statisticsPrimaryTextColor(for colorScheme: ColorScheme) -> Color {
  colorScheme == .dark ? Color(hex: 0xFEFEFE) : Color(hex: 0x070707)
}

private func statisticsSecondaryTextColor(for colorScheme: ColorScheme) -> Color {
  statisticsPrimaryTextColor(for: colorScheme).opacity(colorScheme == .dark ? 0.76 : 0.68)
}

private func statisticsTertiaryTextColor(for colorScheme: ColorScheme) -> Color {
  statisticsPrimaryTextColor(for: colorScheme).opacity(colorScheme == .dark ? 0.56 : 0.48)
}

private func pieColor(for index: Int, colorScheme: ColorScheme) -> Color {
  let lightPalette: [Color] = [
    Color(hex: 0x070707),
    Color(hex: 0x3A5A40),
    Color(hex: 0x6B8F71),
    Color(hex: 0xA3B18A),
    Color(hex: 0x588157),
    Color(hex: 0x344E41),
  ]
  let darkPalette: [Color] = [
    Color(hex: 0xFEFEFE),
    Color(hex: 0xD8F3DC),
    Color(hex: 0x95D5B2),
    Color(hex: 0x74C69D),
    Color(hex: 0x52B788),
    Color(hex: 0x40916C),
  ]

  let palette = colorScheme == .dark ? darkPalette : lightPalette
  return palette[index % palette.count]
}

extension Color {
  fileprivate init(hex: UInt32) {
    self.init(nsColor: .fromHex(hex))
  }
}

extension NSColor {
  fileprivate static func fromHex(_ hex: UInt32) -> NSColor {
    let red = CGFloat((hex >> 16) & 0xFF) / 255
    let green = CGFloat((hex >> 8) & 0xFF) / 255
    let blue = CGFloat(hex & 0xFF) / 255
    return NSColor(red: red, green: green, blue: blue, alpha: 1)
  }
}
