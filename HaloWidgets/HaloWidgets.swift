import SwiftUI
import WidgetKit

// MARK: - 倒数日小组件（支持桌面小/中号 + 锁屏圆形/矩形）

private struct CountdownEntry: TimelineEntry {
    let date: Date
    let item: CountdownItem?
    let totalCount: Int
}

private struct CountdownProvider: TimelineProvider {
    func placeholder(in context: Context) -> CountdownEntry {
        CountdownEntry(
            date: Date(),
            item: CountdownItem(title: "目标里程碑", targetDate: Date().addingTimeInterval(86400 * 12)),
            totalCount: 1
        )
    }

    func getSnapshot(in context: Context, completion: @escaping (CountdownEntry) -> Void) {
        completion(loadEntry())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<CountdownEntry>) -> Void) {
        let entry = loadEntry()
        let tomorrow = Calendar.current.startOfDay(for: Date().addingTimeInterval(86400))
        completion(Timeline(entries: [entry], policy: .after(tomorrow)))
    }

    private func loadEntry() -> CountdownEntry {
        let items = FocusSharedStorage.loadCountdowns().sorted { a, b in
            let da = a.daysRemaining()
            let db = b.daysRemaining()
            if (da >= 0) != (db >= 0) { return da >= 0 }
            return abs(da) < abs(db)
        }
        return CountdownEntry(date: Date(), item: items.first, totalCount: items.count)
    }
}

struct HaloCountdownWidget: Widget {
    let kind = "HaloCountdownWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: CountdownProvider()) { entry in
            CountdownWidgetView(entry: entry)
                .containerBackground(.fill.tertiary, for: .widget)
        }
        .configurationDisplayName("Halo 倒数日")
        .description("在桌面或锁屏一眼查看最近的重要日子。")
        .supportedFamilies([
            .systemSmall,
            .systemMedium,
            .accessoryCircular,
            .accessoryRectangular
        ])
    }
}

private struct CountdownWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: CountdownEntry

    private let haloBlue = Color(red: 0x25 / 255, green: 0x63 / 255, blue: 0xEB / 255)

    var body: some View {
        switch family {
        case .accessoryCircular:
            ZStack {
                AccessoryWidgetBackground()
                if let item = entry.item {
                    VStack(spacing: 0) {
                        Text("\(abs(item.daysRemaining(from: entry.date)))")
                            .font(.system(size: 18, weight: .bold, design: .rounded))
                            .monospacedDigit()
                        Text("天")
                            .font(.system(size: 9, weight: .semibold))
                    }
                } else {
                    Image(systemName: "calendar")
                }
            }

        case .accessoryRectangular:
            VStack(alignment: .leading, spacing: 2) {
                if let item = entry.item {
                    Text(item.title)
                        .font(.system(size: 13, weight: .semibold))
                        .lineLimit(1)
                    Text(item.statusText(from: entry.date))
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                        .monospacedDigit()
                } else {
                    Text("Halo 倒数日")
                        .font(.system(size: 13, weight: .semibold))
                    Text("在 App 内添加事件")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

        case .systemMedium:
            HStack(spacing: 14) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("HALO / COUNTDOWN")
                        .font(.system(size: 10, weight: .bold))
                        .tracking(1.2)
                        .foregroundStyle(haloBlue)
                    if let item = entry.item {
                        Text(item.title)
                            .font(.system(size: 18, weight: .bold))
                            .lineLimit(1)
                        Text(item.targetDate.formatted(date: .abbreviated, time: .omitted))
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                    } else {
                        Text("还没有倒数日")
                            .font(.system(size: 16, weight: .bold))
                        Text("打开 Halo 添加目标日期")
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer(minLength: 0)
                if let item = entry.item {
                    let days = item.daysRemaining(from: entry.date)
                    VStack(alignment: .trailing, spacing: 2) {
                        Text("\(abs(days))")
                            .font(.system(size: 38, weight: .bold, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(haloBlue)
                        Text(days == 0 ? "今天" : (days > 0 ? "天后" : "天前"))
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .padding(4)

        default:
            VStack(alignment: .leading, spacing: 6) {
                Text("HALO")
                    .font(.system(size: 10, weight: .bold))
                    .tracking(1.4)
                    .foregroundStyle(haloBlue)
                Spacer()
                if let item = entry.item {
                    let days = item.daysRemaining(from: entry.date)
                    Text("\(abs(days))")
                        .font(.system(size: 38, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(haloBlue)
                    Text(item.title)
                        .font(.system(size: 14, weight: .bold))
                        .lineLimit(1)
                    Text(days == 0 ? "就是今天" : (days > 0 ? "天后到来" : "天前"))
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                } else {
                    Text("添加倒数日")
                        .font(.system(size: 15, weight: .bold))
                    Text("同步到桌面")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

// MARK: - 专注光环番茄钟小组件（支持桌面小号 + 锁屏圆形/单行）

private struct FocusTimerEntry: TimelineEntry {
    let date: Date
    let timer: FocusTimerState
}

private struct FocusTimerProvider: TimelineProvider {
    func placeholder(in context: Context) -> FocusTimerEntry {
        FocusTimerEntry(date: Date(), timer: FocusTimerState())
    }

    func getSnapshot(in context: Context, completion: @escaping (FocusTimerEntry) -> Void) {
        completion(FocusTimerEntry(date: Date(), timer: FocusSharedStorage.loadTimer()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<FocusTimerEntry>) -> Void) {
        let state = FocusSharedStorage.loadTimer()
        let now = Date()
        var entries = [FocusTimerEntry(date: now, timer: state)]
        if state.isRunning, let endDate = state.endDate, endDate > now {
            var finished = state
            finished.isRunning = false
            finished.remainingSeconds = 0
            entries.append(FocusTimerEntry(date: endDate, timer: finished))
        }
        let refresh = (state.isRunning ? state.endDate : nil) ?? now.addingTimeInterval(1800)
        completion(Timeline(entries: entries, policy: .after(refresh)))
    }
}

struct HaloFocusWidget: Widget {
    let kind = "HaloFocusWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: FocusTimerProvider()) { entry in
            FocusWidgetView(entry: entry)
                .containerBackground(.fill.tertiary, for: .widget)
        }
        .configurationDisplayName("Halo 专注光环")
        .description("实时显示番茄钟剩余专注时间。")
        .supportedFamilies([
            .systemSmall,
            .accessoryCircular,
            .accessoryInline
        ])
    }
}

private struct FocusWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: FocusTimerEntry

    private let haloBlue = Color(red: 0x25 / 255, green: 0x63 / 255, blue: 0xEB / 255)

    private func formatted(_ sec: Int) -> String {
        String(format: "%02d:%02d", sec / 60, sec % 60)
    }

    var body: some View {
        let isLive = entry.timer.isRunning && (entry.timer.endDate ?? .distantPast) > entry.date
        let remaining = entry.timer.effectiveRemaining(at: entry.date)

        switch family {
        case .accessoryCircular:
            ZStack {
                AccessoryWidgetBackground()
                VStack(spacing: 1) {
                    Image(systemName: isLive ? "flame.fill" : "timer")
                        .font(.system(size: 12))
                    if isLive, let endDate = entry.timer.endDate {
                        Text(endDate, style: .timer)
                            .font(.system(size: 12, weight: .bold, design: .rounded))
                            .monospacedDigit()
                            .multilineTextAlignment(.center)
                    } else {
                        Text(formatted(remaining))
                            .font(.system(size: 12, weight: .bold, design: .rounded))
                            .monospacedDigit()
                    }
                }
            }

        case .accessoryInline:
            if isLive, let endDate = entry.timer.endDate {
                HStack(spacing: 4) {
                    Image(systemName: "flame.fill")
                    Text(endDate, style: .timer)
                }
            } else {
                Label("专注 \(formatted(remaining))", systemImage: "timer")
            }

        default:
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("HALO")
                        .font(.system(size: 10, weight: .bold))
                        .tracking(1.4)
                        .foregroundStyle(haloBlue)
                    Spacer()
                    Image(systemName: isLive ? "flame.fill" : "pause.circle")
                        .font(.system(size: 13))
                        .foregroundStyle(isLive ? haloBlue : .secondary)
                }
                Spacer()
                if isLive, let endDate = entry.timer.endDate {
                    Text(endDate, style: .timer)
                        .font(.system(size: 32, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(haloBlue)
                } else {
                    Text(formatted(remaining))
                        .font(.system(size: 32, weight: .bold, design: .rounded))
                        .monospacedDigit()
                }
                Text(entry.timer.label)
                    .font(.system(size: 13, weight: .semibold))
                    .lineLimit(1)
                Text(isLive ? "进行中" : "点开继续专注")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

@main
struct HaloWidgetBundle: WidgetBundle {
    var body: some Widget {
        HaloCountdownWidget()
        HaloFocusWidget()
    }
}
