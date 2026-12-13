import Foundation
import UserNotifications

/// 订阅模型：金额 + 周期 + 续费日。数据存 UserDefaults（Codable JSON）。
struct Subscription: Identifiable, Codable, Equatable {
    enum Cycle: String, Codable, CaseIterable {
        case monthly
        case yearly

        var label: String { self == .monthly ? "每月" : "每年" }
        var unitLabel: String { self == .monthly ? "/月" : "/年" }
    }

    var id = UUID()
    var name: String
    var amount: Double
    var cycle: Cycle = .monthly
    /// 续费日（1...31，超出当月天数时按月末）
    var renewalDay: Int
    /// 年付的续费月（1...12），月付忽略
    var renewalMonth: Int = 1
    var note: String = ""
    var reminderEnabled: Bool = true

    /// 折算月均金额，用于顶部汇总
    var monthlyEquivalent: Double {
        cycle == .monthly ? amount : amount / 12
    }

    var amountText: String {
        let value = amount.truncatingRemainder(dividingBy: 1) == 0
            ? String(format: "%.0f", amount)
            : String(format: "%.2f", amount)
        return "¥\(value)"
    }

    var renewalText: String {
        switch cycle {
        case .monthly: return "每月 \(renewalDay) 日续费"
        case .yearly: return "每年 \(renewalMonth) 月 \(renewalDay) 日续费"
        }
    }

    /// 下一次续费日期（今天续费算今天）
    func nextRenewalDate(from now: Date = Date(),
                         calendar: Calendar = .current) -> Date {
        let today = calendar.startOfDay(for: now)
        func clampedDate(year: Int, month: Int) -> Date {
            var components = DateComponents(year: year, month: month, day: 1)
            let first = calendar.date(from: components) ?? today
            let daysInMonth = calendar.range(of: .day, in: .month, for: first)?.count ?? 28
            components.day = min(max(renewalDay, 1), daysInMonth)
            return calendar.date(from: components) ?? today
        }
        switch cycle {
        case .monthly:
            let year = calendar.component(.year, from: today)
            let month = calendar.component(.month, from: today)
            let candidate = clampedDate(year: year, month: month)
            if candidate >= today { return candidate }
            let next = calendar.date(byAdding: .month, value: 1, to: candidate) ?? candidate
            return clampedDate(year: calendar.component(.year, from: next),
                               month: calendar.component(.month, from: next))
        case .yearly:
            let year = calendar.component(.year, from: today)
            let candidate = clampedDate(year: year, month: min(max(renewalMonth, 1), 12))
            if candidate >= today { return candidate }
            return clampedDate(year: year + 1, month: min(max(renewalMonth, 1), 12))
        }
    }

    /// 距下次续费天数（0 = 今天）
    func daysUntilRenewal(from now: Date = Date(),
                          calendar: Calendar = .current) -> Int {
        let today = calendar.startOfDay(for: now)
        let target = calendar.startOfDay(for: nextRenewalDate(from: now, calendar: calendar))
        return calendar.dateComponents([.day], from: today, to: target).day ?? 0
    }

    /// 续费前 3 天 09:00 的提醒时刻；已过则顺延一个周期
    func reminderDate(from now: Date = Date(),
                      calendar: Calendar = .current) -> Date {
        func reminder(for renewal: Date) -> Date {
            let base = calendar.date(byAdding: .day, value: -3, to: renewal) ?? renewal
            return calendar.date(bySettingHour: 9, minute: 0, second: 0, of: base) ?? base
        }
        let first = reminder(for: nextRenewalDate(from: now, calendar: calendar))
        if first > now { return first }
        let step: Calendar.Component = cycle == .monthly ? .month : .year
        let following = calendar.date(byAdding: step, value: 1,
                                      to: nextRenewalDate(from: now, calendar: calendar))
            ?? nextRenewalDate(from: now, calendar: calendar)
        return reminder(for: following)
    }
}

/// 订阅仓库：UserDefaults 持久化 + 本地通知同步。
@MainActor
final class SubscriptionStore: ObservableObject {
    @Published private(set) var subscriptions: [Subscription] = []

    private let storageKey = "halo.subscriptions.v1"
    private let seededKey = "halo.subscriptions.seeded.v1"

    init() {
        load()
    }

    var monthlyTotal: Double {
        subscriptions.reduce(0) { $0 + $1.monthlyEquivalent }
    }

    var monthlyTotalText: String {
        let total = monthlyTotal
        return total.truncatingRemainder(dividingBy: 1) == 0
            ? String(format: "¥%.0f", total)
            : String(format: "¥%.2f", total)
    }

    /// 按距续费天数排序，最近的在前
    var sorted: [Subscription] {
        subscriptions.sorted { $0.daysUntilRenewal() < $1.daysUntilRenewal() }
    }

    func upsert(_ subscription: Subscription) {
        if let index = subscriptions.firstIndex(where: { $0.id == subscription.id }) {
            subscriptions[index] = subscription
        } else {
            subscriptions.append(subscription)
        }
        persist()
        rescheduleNotifications()
    }

    func delete(_ subscription: Subscription) {
        subscriptions.removeAll { $0.id == subscription.id }
        persist()
        UNUserNotificationCenter.current()
            .removePendingNotificationRequests(withIdentifiers: [Self.notificationID(subscription)])
        rescheduleNotifications()
    }

    // MARK: - 持久化

    private func load() {
        let defaults = UserDefaults.standard
        if let data = defaults.data(forKey: storageKey),
           let decoded = try? JSONDecoder().decode([Subscription].self, from: data) {
            subscriptions = decoded
            return
        }
        // 首次启动预填用户已确认的 3 个订阅（合计 ¥51/月）
        if !defaults.bool(forKey: seededKey) {
            subscriptions = [
                Subscription(name: "iCloud+ 200GB", amount: 21, cycle: .monthly,
                             renewalDay: 16, note: "家庭共享"),
                Subscription(name: "网易云音乐黑胶VIP", amount: 5, cycle: .monthly,
                             renewalDay: 2, note: "优惠至 2027-11-01，后 ¥15/月"),
                Subscription(name: "TNT 加速器", amount: 25, cycle: .monthly,
                             renewalDay: 4, note: "2027-01-04 到期 · 250G/月"),
            ]
            defaults.set(true, forKey: seededKey)
            persist()
        }
    }

    private func persist() {
        if let data = try? JSONEncoder().encode(subscriptions) {
            UserDefaults.standard.set(data, forKey: storageKey)
        }
    }

    // MARK: - 本地通知（续费前 3 天 09:00）

    static func notificationID(_ subscription: Subscription) -> String {
        "halo-sub-\(subscription.id.uuidString)"
    }

    /// 首次进订阅页时请求权限，授权后排通知
    func requestPermissionAndSchedule() {
        let center = UNUserNotificationCenter.current()
        center.getNotificationSettings { settings in
            Task { @MainActor in
                switch settings.authorizationStatus {
                case .notDetermined:
                    let granted = (try? await center.requestAuthorization(
                        options: [.alert, .badge, .sound])) ?? false
                    if granted { self.rescheduleNotifications() }
                case .authorized, .provisional, .ephemeral:
                    self.rescheduleNotifications()
                default:
                    break
                }
            }
        }
    }

    /// 全量重排：先清掉本 App 的订阅通知，再按当前列表逐个排
    func rescheduleNotifications() {
        let center = UNUserNotificationCenter.current()
        let current = subscriptions
        center.getPendingNotificationRequests { requests in
            let stale = requests.map(\.identifier).filter { $0.hasPrefix("halo-sub-") }
            center.removePendingNotificationRequests(withIdentifiers: stale)
            let calendar = Calendar.current
            for subscription in current where subscription.reminderEnabled {
                let fireDate = subscription.reminderDate(calendar: calendar)
                guard fireDate > Date() else { continue }
                let content = UNMutableNotificationContent()
                content.title = "订阅续费提醒"
                content.body = "\(subscription.name) 将在 3 天后续费 \(subscription.amountText)\(subscription.cycle.unitLabel)"
                content.sound = .default
                let components = calendar.dateComponents(
                    [.year, .month, .day, .hour, .minute], from: fireDate)
                let trigger = UNCalendarNotificationTrigger(
                    dateMatching: components, repeats: false)
                let request = UNNotificationRequest(
                    identifier: Self.notificationID(subscription),
                    content: content, trigger: trigger)
                center.add(request)
            }
        }
    }
}
