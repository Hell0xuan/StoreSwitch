import Foundation
import Security
import UIKit

/// 剪贴板历史（小功能）：进页/回前台时同步系统剪贴板，本地保存。
/// iOS 限制：后台无法静默读取，靠打开本页捕获；读取时系统可能弹粘贴提示。
struct ClipItem: Codable, Identifiable, Equatable {
    var id = UUID()
    var text: String
    var pinned = false
    var date = Date()
}

@MainActor
final class ClipboardStore: ObservableObject {
    @Published private(set) var items: [ClipItem] = []
    private let key = "halo.clipboard.v1"
    private var lastChangeCount = -1
    /// 与键盘扩展共享（App Group）；无权限时退回标准存储
    /// 运行时读自己签名里的 App Group，签名工具改了组名也能对上
    static var appGroupID: String? {
        guard let task = SecTaskCreateFromSelf(nil),
              let value = SecTaskCopyValueForEntitlement(
                task, "com.apple.security.application-groups" as CFString, nil),
              let groups = value as? [String] else { return nil }
        return groups.first
    }

    static var sharedDefaults: UserDefaults {
        if let group = appGroupID,
           let defaults = UserDefaults(suiteName: group) {
            return defaults
        }
        return UserDefaults(suiteName: "group.com.storeswitch.app") ?? .standard
    }

    init() { load() }

    /// 同步系统剪贴板：有新内容就入历史（去重、置顶不被挤掉）
    func syncFromPasteboard() {
        let board = UIPasteboard.general
        guard board.changeCount != lastChangeCount else { return }
        guard let text = board.string?.trimmingCharacters(in: .whitespacesAndNewlines),
              !text.isEmpty else { return }
        lastChangeCount = board.changeCount
        if let index = items.firstIndex(where: { $0.text == text }) {
            var item = items.remove(at: index)
            item.date = Date()
            items.insert(item, at: 0)
        } else {
            items.insert(ClipItem(text: text), at: 0)
        }
        trim()
        save()
    }

    func copy(_ item: ClipItem) {
        UIPasteboard.general.string = item.text
        lastChangeCount = UIPasteboard.general.changeCount
    }

    func togglePin(_ item: ClipItem) {
        guard let index = items.firstIndex(of: item) else { return }
        items[index].pinned.toggle()
        sort()
        save()
    }

    func remove(_ item: ClipItem) {
        items.removeAll { $0.id == item.id }
        save()
    }

    func clearUnpinned() {
        items.removeAll { !$0.pinned }
        save()
    }

    private func sort() {
        items.sort {
            if $0.pinned != $1.pinned { return $0.pinned }
            return $0.date > $1.date
        }
    }

    private func trim() {
        sort()
        let pinned = items.filter(\.pinned)
        let rest = items.filter { !$0.pinned }.prefix(100)
        items = pinned + Array(rest)
        sort()
    }

    func reload() { load() }

    private func load() {
        guard let data = Self.sharedDefaults.data(forKey: key),
              let decoded = try? JSONDecoder().decode([ClipItem].self, from: data)
        else { return }
        items = decoded
        sort()
    }

    private func save() {
        if let data = try? JSONEncoder().encode(items) {
            Self.sharedDefaults.set(data, forKey: key)
        }
    }
}
