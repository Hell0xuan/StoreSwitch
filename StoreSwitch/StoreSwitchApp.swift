import SwiftUI

// 光环 Halo —— 多功能工作站：商店（账号切换+逛榜单+原生下载）/ 剪贴板 / 订阅。
// 内部工程名 StoreSwitch，bundle id com.storeswitch.app。

@main
struct StoreSwitchApp: App {
    @StateObject private var manager = StoreManager()
    @State private var selectedTab = 0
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
                    ClipboardView().tag(1)
                    SubscriptionsView().tag(2)
                }
                .toolbar(.hidden, for: .tabBar)
                tabBar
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
