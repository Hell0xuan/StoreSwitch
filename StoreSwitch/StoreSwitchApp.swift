import SwiftUI

// 环轨商店 Orbit —— 一键切换 App Store 地区账号，App 内搜索、下载、安装。
// 内部工程名 StoreSwitch，bundle id com.storeswitch.app。

@main
struct StoreSwitchApp: App {
    @StateObject private var manager = StoreManager()

    var body: some Scene {
        WindowGroup {
            TabView {
                StoreView()
                    .tabItem { Label("商店", systemImage: "bag") }
                AccountsView()
                    .tabItem { Label("账号", systemImage: "person.crop.circle") }
                DownloadsView()
                    .tabItem { Label("下载", systemImage: "arrow.down.circle") }
            }
            .environmentObject(manager)
            .preferredColorScheme(.dark)
        }
    }
}
