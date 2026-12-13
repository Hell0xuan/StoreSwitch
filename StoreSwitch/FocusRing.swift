import Foundation
import UserNotifications
#if canImport(WidgetKit)
import WidgetKit
#endif

// 专注光环（番茄钟 + 倒数日）共享模型与存储（主 App 与 HaloWidgets 小组件共用，禁止引入 UIKit）。

struct CountdownItem: Identifiable, Codable, Equatable {
    var id = UUID()
    var title: String
    var targetDate: Date
    var note: String = ""

    func daysRemaining(from now: Date = Date(), calendar: Calendar = .current) -> Int {
        let startToday = calendar.startOfDay(for: now)
        let startTarget = calendar.startOfDay(for: targetDate)
        return calendar.dateComponents([.day], from: startToday, to: startTarget).day ?? 0
    }

    func statusText(from now: Date = Date()) -> String {
        let days = daysRemaining(from: now)
        if days == 0 { return "就是今天" }
        if days > 0 { return "还有 \(days) 天" }
        return "已过 \(abs(days)) 天"
    }
}

struct FocusTimerState: Codable, Equatable {
    var durationSeconds: Int = 25 * 60
    var remainingSeconds: Int = 25 * 60
    var endDate: Date? = nil
    var isRunning: Bool = false
    var label: String = "深度专注"

    func effectiveRemaining(at now: Date = Date()) -> Int {
        if isRunning, let endDate {
            return max(0, Int(ceil(endDate.timeIntervalSince(now))))
        }
        return max(0, remainingSeconds)
    }

    func progress(at now: Date = Date()) -> Double {
        guard durationSeconds > 0 else { return 0 }
        let remaining = Double(effectiveRemaining(at: now))
        return min(max(remaining / Double(durationSeconds), 0), 1)
    }
}

enum FocusSharedStorage {
    private static let countdownsKey = "halo.focus.countdowns.v1"
    private static let seededKey = "halo.focus.countdowns.seeded.v1"
    private static let timerKey = "halo.focus.timer.v1"

    static var appGroupID: String? {
        var urls: [URL] = []
        urls.append(Bundle.main.bundleURL.appendingPathComponent("embedded.mobileprovision"))
        urls.append(Bundle.main.bundleURL
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("embedded.mobileprovision"))
        for url in urls {
            guard let data = try? Data(contentsOf: url),
                  let text = String(data: data, encoding: .isoLatin1),
                  let start = text.range(of: "<?xml"),
                  let end = text.range(of: "</plist>"),
                  let plistData = String(text[start.lowerBound..<end.upperBound]).data(using: .utf8),
                  let plist = try? PropertyListSerialization.propertyList(
                      from: plistData, options: [], format: nil) as? [String: Any],
                  let entitlements = plist["Entitlements"] as? [String: Any],
                  let groups = entitlements["com.apple.security.application-groups"] as? [String],
                  let first = groups.first else { continue }
            return first
        }
        return nil
    }

    static var sharedDefaults: UserDefaults {
        if let group = appGroupID,
           let defaults = UserDefaults(suiteName: group) {
            return defaults
        }
        return UserDefaults(suiteName: "group.com.storeswitch.app") ?? .standard
    }

    static func loadCountdowns() -> [CountdownItem] {
        let defaults = sharedDefaults
        if let data = defaults.data(forKey: countdownsKey),
           let decoded = try? JSONDecoder().decode([CountdownItem].self, from: data) {
            return decoded
        }
        if !defaults.bool(forKey: seededKey) {
            let calendar = Calendar.current
            let nextMonth = calendar.date(byAdding: .day, value: 18, to: Date()) ?? Date()
            let sample = [
                CountdownItem(title: "目标里程碑", targetDate: nextMonth, note: "点按右上 + 可自定义倒数日")
            ]
            defaults.set(true, forKey: seededKey)
            saveCountdowns(sample)
            return sample
        }
        return []
    }

    static func saveCountdowns(_ items: [CountdownItem]) {
        if let data = try? JSONEncoder().encode(items) {
            sharedDefaults.set(data, forKey: countdownsKey)
        }
        reloadWidgets()
    }

    static func loadTimer() -> FocusTimerState {
        guard let data = sharedDefaults.data(forKey: timerKey),
              let decoded = try? JSONDecoder().decode(FocusTimerState.self, from: data) else {
            return FocusTimerState()
        }
        return decoded
    }

    static func saveTimer(_ state: FocusTimerState) {
        if let data = try? JSONEncoder().encode(state) {
            sharedDefaults.set(data, forKey: timerKey)
        }
        reloadWidgets()
    }

    static func reloadWidgets() {
        #if canImport(WidgetKit)
        WidgetCenter.shared.reloadAllTimelines()
        #endif
    }
}

@MainActor
final class FocusRingStore: ObservableObject {
    @Published private(set) var countdowns: [CountdownItem] = []
    @Published private(set) var timerState: FocusTimerState
    @Published private(set) var displayRemaining: Int
    @Published var finishedNotice: String?

    private var ticker: Timer?
    private let focusNotificationID = "halo-focus-timer-done"

    init() {
        let items = FocusSharedStorage.loadCountdowns()
        let timer = FocusSharedStorage.loadTimer()
        self.countdowns = items
        self.timerState = timer
        self.displayRemaining = timer.effectiveRemaining()
        if timer.isRunning {
            syncTick()
            startTicker()
        }
    }

    var sortedCountdowns: [CountdownItem] {
        countdowns.sorted { a, b in
            let da = a.daysRemaining()
            let db = b.daysRemaining()
            if (da >= 0) != (db >= 0) { return da >= 0 }
            return abs(da) < abs(db)
        }
    }

    var progress: Double {
        guard timerState.durationSeconds > 0 else { return 0 }
        return min(max(Double(displayRemaining) / Double(timerState.durationSeconds), 0), 1)
    }

    var formattedRemaining: String {
        let minutes = displayRemaining / 60
        let seconds = displayRemaining % 60
        return String(format: "%02d:%02d", minutes, seconds)
    }

    func reload() {
        countdowns = FocusSharedStorage.loadCountdowns()
        timerState = FocusSharedStorage.loadTimer()
        syncTick()
        if timerState.isRunning {
            startTicker()
        } else {
            stopTicker()
        }
    }

    func startPreset(minutes: Int, label: String) {
        let total = max(1, minutes) * 60
        let end = Date().addingTimeInterval(TimeInterval(total))
        timerState = FocusTimerState(
            durationSeconds: total,
            remainingSeconds: total,
            endDate: end,
            isRunning: true,
            label: label
        )
        displayRemaining = total
        finishedNotice = nil
        FocusSharedStorage.saveTimer(timerState)
        scheduleCompletionNotification(at: end, label: label)
        startTicker()
    }

    func togglePlayPause() {
        if timerState.isRunning {
            let left = timerState.effectiveRemaining()
            timerState.remainingSeconds = left
            timerState.endDate = nil
            timerState.isRunning = false
            displayRemaining = left
            FocusSharedStorage.saveTimer(timerState)
            cancelCompletionNotification()
            stopTicker()
        } else {
            if timerState.remainingSeconds <= 0 {
                timerState.remainingSeconds = timerState.durationSeconds
            }
            let end = Date().addingTimeInterval(TimeInterval(timerState.remainingSeconds))
            timerState.endDate = end
            timerState.isRunning = true
            displayRemaining = timerState.remainingSeconds
            finishedNotice = nil
            FocusSharedStorage.saveTimer(timerState)
            scheduleCompletionNotification(at: end, label: timerState.label)
            startTicker()
        }
    }

    func resetTimer() {
        stopTicker()
        cancelCompletionNotification()
        timerState.remainingSeconds = timerState.durationSeconds
        timerState.endDate = nil
        timerState.isRunning = false
        displayRemaining = timerState.durationSeconds
        finishedNotice = nil
        FocusSharedStorage.saveTimer(timerState)
    }

    func upsertCountdown(_ item: CountdownItem) {
        if let index = countdowns.firstIndex(where: { $0.id == item.id }) {
            countdowns[index] = item
        } else {
            countdowns.append(item)
        }
        FocusSharedStorage.saveCountdowns(countdowns)
    }

    func deleteCountdown(_ item: CountdownItem) {
        countdowns.removeAll { $0.id == item.id }
        FocusSharedStorage.saveCountdowns(countdowns)
    }

    private func startTicker() {
        stopTicker()
        ticker = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.syncTick()
            }
        }
    }

    private func stopTicker() {
        ticker?.invalidate()
        ticker = nil
    }

    private func syncTick() {
        guard timerState.isRunning else {
            displayRemaining = timerState.remainingSeconds
            return
        }
        let left = timerState.effectiveRemaining()
        displayRemaining = left
        if left == 0 {
            timerState.isRunning = false
            timerState.endDate = nil
            timerState.remainingSeconds = 0
            finishedNotice = "\(timerState.label)已完成"
            FocusSharedStorage.saveTimer(timerState)
            stopTicker()
        }
    }

    private func scheduleCompletionNotification(at date: Date, label: String) {
        let center = UNUserNotificationCenter.current()
        center.getNotificationSettings { settings in
            let schedule = {
                center.removePendingNotificationRequests(withIdentifiers: [self.focusNotificationID])
                let content = UNMutableNotificationContent()
                content.title = "专注光环已闭合"
                content.body = "「\(label)」计时结束，休息一下吧。"
                content.sound = .default
                let interval = max(1, date.timeIntervalSinceNow)
                let trigger = UNTimeIntervalNotificationTrigger(timeInterval: interval, repeats: false)
                let req = UNNotificationRequest(
                    identifier: self.focusNotificationID,
                    content: content,
                    trigger: trigger
                )
                center.add(req)
            }
            if settings.authorizationStatus == .notDetermined {
                center.requestAuthorization(options: [.alert, .sound]) { granted, _ in
                    if granted { schedule() }
                }
            } else if settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional {
                schedule()
            }
        }
    }

    private func cancelCompletionNotification() {
        UNUserNotificationCenter.current()
            .removePendingNotificationRequests(withIdentifiers: [focusNotificationID])
    }
}
