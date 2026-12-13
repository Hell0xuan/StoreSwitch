import SwiftUI

// 光环 Halo —— 一键切换 App Store 地区账号，App 内搜索、下载、安装，附订阅提醒。
// 内部工程名 StoreSwitch，bundle id com.storeswitch.app。

@main
struct StoreSwitchApp: App {
    @StateObject private var manager = StoreManager()
    @State private var selectedTab = 0

    var body: some Scene {
        WindowGroup {
            TabView(selection: $selectedTab) {
                StoreView()
                    .tabItem { Label("商店", systemImage: "bag") }
                    .tag(0)
                ClipboardView()
                    .tabItem { Label("剪贴板", systemImage: "doc.on.clipboard") }
                    .tag(1)
                SubscriptionsView()
                    .tabItem { Label("订阅", systemImage: "calendar.badge.clock") }
                    .tag(2)
            }
            .tint(OrbitColor.highlight)
            .environmentObject(manager)
            .preferredColorScheme(.light)
        }
    }
}
