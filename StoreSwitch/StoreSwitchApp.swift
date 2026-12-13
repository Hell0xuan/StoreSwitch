import SwiftUI
import UIKit

// 光环 Halo —— 多功能工作站：商店（账号切换+逛榜单+原生下载）/ 剪贴板 / 订阅。
// 内部工程名 StoreSwitch，bundle id com.storeswitch.app。

@main
struct StoreSwitchApp: App {
    @StateObject private var manager = StoreManager()
    @StateObject private var clipboard = ClipboardStore()
    @Environment(\.scenePhase) private var scenePhase
    @State private var selectedTab = 0
    @AppStorage("halo.keyboardGuideShown") private var keyboardGuideShown = false
    @State private var showingKeyboardGuide = false
    @Namespace private var tabLens
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let tabs: [(title: String, icon: String)] = [
        ("商店", "bag"),
        ("剪贴板", "doc.on.clipboard"),
        ("订阅", "calendar.badge.clock")
    ]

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
            .sheet(isPresented: $showingKeyboardGuide) {
                KeyboardGuideView {
                    keyboardGuideShown = true
                    showingKeyboardGuide = false
                }
            }
            .onChange(of: scenePhase) { _, phase in
                // 回到前台自动收录剪贴板（设置里允许粘贴后不弹提示）
                if phase == .active { clipboard.syncFromPasteboard() }
            }
            .onAppear {
                clipboard.syncFromPasteboard()
                if !keyboardGuideShown {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
                        showingKeyboardGuide = true
                    }
                }
            }
            .tint(OrbitColor.highlight)
            .environmentObject(manager)
            .preferredColorScheme(.light)
        }
    }
}

/// 首次打开引导：添加剪贴板键盘
struct KeyboardGuideView: View {
    var onDone: () -> Void
    var body: some View {
        VStack(spacing: 20) {
            Image(systemName: "keyboard")
                .font(.system(size: 44, weight: .semibold))
                .foregroundStyle(OrbitColor.primary)
                .padding(.top, 36)
            Text("添加剪贴板键盘")
                .font(.system(size: 24, weight: .bold))
                .foregroundStyle(OrbitColor.text)
            VStack(alignment: .leading, spacing: 14) {
                guideRow("1", "打开设置 → 通用 → 键盘 → 键盘")
                guideRow("2", "添加新键盘，选择「Halo 剪贴板」")
                guideRow("3", "点 Halo 剪贴板，打开「允许完全访问」")
                guideRow("4", "打字时长按地球键，就能切到剪贴板键盘")
            }
            .padding(.horizontal, 28)
            Button {
                if let url = URL(string: UIApplication.openSettingsURLString) {
                    UIApplication.shared.open(url)
                }
            } label: {
                Text("去设置添加")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 50)
                    .background(Capsule().fill(OrbitColor.primary))
            }
            .buttonStyle(OrbitCardButtonStyle())
            .padding(.horizontal, 28)
            Button("稍后再说") { onDone() }
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(OrbitColor.muted)
            Spacer()
        }
        .background(OrbitColor.background)
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }

    private func guideRow(_ number: String, _ text: String) -> some View {
        HStack(spacing: 12) {
            Text(number)
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 24, height: 24)
                .background(Circle().fill(OrbitColor.primary))
            Text(text)
                .font(.system(size: 15))
                .foregroundStyle(OrbitColor.text)
            Spacer(minLength: 0)
        }
    }
}
