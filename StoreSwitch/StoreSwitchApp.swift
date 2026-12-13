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
            ZStack(alignment: .bottom) {
                TabView(selection: $selectedTab) {
                    StoreView().tag(0)
                        .toolbar(.hidden, for: .tabBar)
                    ClipboardView().tag(1)
                        .toolbar(.hidden, for: .tabBar)
                    SubscriptionsView().tag(2)
                        .toolbar(.hidden, for: .tabBar)
                }
                .onAppear {
                    // 只保留液态玻璃自绘栏，原生 tab bar 彻底隐藏
                    UITabBar.appearance().isHidden = true
                }
                tabBar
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

    /// 底部透镜旅行：选中态是浅蓝透镜胶囊，弹簧滑动落定（Liquid Glass travel）
    private var tabBar: some View {
        HStack(spacing: OrbitSpace.sm) {
            ForEach(Array(tabs.enumerated()), id: \.offset) { index, tab in
                let selected = selectedTab == index
                Button {
                    withAnimation(reduceMotion ? .easeOut(duration: 0.15) : OrbitMotion.slide) {
                        selectedTab = index
                    }
                } label: {
                    VStack(spacing: 3) {
                        Image(systemName: tab.icon)
                            .font(.system(size: 19, weight: .semibold))
                        Text(tab.title)
                            .font(.system(size: 11, weight: .semibold))
                    }
                    .foregroundStyle(selected ? OrbitColor.primary : OrbitColor.muted)
                    .frame(maxWidth: .infinity)
                    .frame(height: 52)
                    .background {
                        if selected {
                            Capsule()
                                .fill(OrbitColor.primarySoft)
                                .overlay {
                                    Capsule().strokeBorder(
                                        OrbitColor.primary.opacity(0.35), lineWidth: 1)
                                }
                                .matchedGeometryEffect(id: "tabLens", in: tabLens)
                        }
                    }
                    .contentShape(Capsule())
                }
                .buttonStyle(OrbitCardButtonStyle())
                .accessibilityLabel(tab.title)
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        .padding(6)
        .background {
            Capsule()
                .fill(.ultraThinMaterial)
                .overlay { Capsule().strokeBorder(OrbitColor.line2, lineWidth: 1) }
                .shadow(color: OrbitColor.primary.opacity(0.12), radius: 18, y: 6)
        }
        .padding(.horizontal, OrbitSpace.lg)
        .padding(.bottom, OrbitSpace.sm)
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
