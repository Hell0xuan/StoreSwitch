import AppIntents
import Foundation
import SwiftUI

enum HaloToolRoute: String, Identifiable, Hashable {
    case dualCamera
    case focusRing
    case mediaTools
    case networkDiagnostics
    case photoCleaner
    case lanTransfer

    var id: String { rawValue }
}

@MainActor
final class HaloRouter: ObservableObject {
    static let shared = HaloRouter()

    @Published var selectedTab = 0
    @Published var activeTool: HaloToolRoute? = nil
    @Published var pendingFocusMinutes: Int? = nil
    @Published var pendingClipboardSync = false

    private init() {}

    func openTool(_ tool: HaloToolRoute) {
        selectedTab = 3
        activeTool = tool
    }
}

// MARK: - 操作按钮 & 快捷指令 Intents

struct OpenDualCameraIntent: AppIntent {
    static var title: LocalizedStringResource = "启动 Halo 前后双摄"
    static var description = IntentDescription("一键打开 Halo 的前后双摄录像模式，适合绑定到 iPhone 操作按钮。")
    static var openAppWhenRun: Bool = true

    @MainActor
    func perform() async throws -> some IntentResult {
        HaloRouter.shared.openTool(.dualCamera)
        return .result()
    }
}

struct StartFocusTimerIntent: AppIntent {
    static var title: LocalizedStringResource = "开始 Halo 专注光环"
    static var description = IntentDescription("打开 Halo 并立即开启指定分钟数的专注番茄钟。")
    static var openAppWhenRun: Bool = true

    @Parameter(title: "时长（分钟）", default: 25)
    var minutes: Int

    @MainActor
    func perform() async throws -> some IntentResult {
        let clamped = min(max(minutes, 1), 180)
        HaloRouter.shared.pendingFocusMinutes = clamped
        HaloRouter.shared.openTool(.focusRing)
        return .result()
    }
}

struct CaptureClipboardIntent: AppIntent {
    static var title: LocalizedStringResource = "收录剪贴板到 Halo"
    static var description = IntentDescription("打开 Halo 剪贴板并立即收录当前复制的内容。")
    static var openAppWhenRun: Bool = true

    @MainActor
    func perform() async throws -> some IntentResult {
        HaloRouter.shared.selectedTab = 1
        HaloRouter.shared.activeTool = nil
        HaloRouter.shared.pendingClipboardSync = true
        return .result()
    }
}

struct OpenNetworkDiagnosticsIntent: AppIntent {
    static var title: LocalizedStringResource = "打开 Halo 网络诊断"
    static var description = IntentDescription("直接进入 Halo 网络诊断仪表盘。")
    static var openAppWhenRun: Bool = true

    @MainActor
    func perform() async throws -> some IntentResult {
        HaloRouter.shared.openTool(.networkDiagnostics)
        return .result()
    }
}

struct HaloShortcutsProvider: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: OpenDualCameraIntent(),
            phrases: [
                "用\(.applicationName)打开前后双摄",
                "使用\(.applicationName)双摄录像"
            ],
            shortTitle: "前后双摄",
            systemImageName: "video.badge.plus"
        )
        AppShortcut(
            intent: StartFocusTimerIntent(),
            phrases: [
                "用\(.applicationName)开始专注",
                "开启\(.applicationName)番茄钟"
            ],
            shortTitle: "专注光环",
            systemImageName: "timer"
        )
        AppShortcut(
            intent: CaptureClipboardIntent(),
            phrases: [
                "用\(.applicationName)收录剪贴板",
                "保存到\(.applicationName)剪贴板"
            ],
            shortTitle: "收录剪贴板",
            systemImageName: "doc.on.clipboard"
        )
        AppShortcut(
            intent: OpenNetworkDiagnosticsIntent(),
            phrases: [
                "用\(.applicationName)测网速",
                "打开\(.applicationName)网络诊断"
            ],
            shortTitle: "网络诊断",
            systemImageName: "network"
        )
    }
}
