import SwiftUI
import UIKit

// 光环 Halo —— 多功能工作站：账号 / 剪贴板 / 订阅。
// 内部工程名 StoreSwitch，bundle id com.storeswitch.app。

@main
struct StoreSwitchApp: App {
    @StateObject private var manager = StoreManager()
    @StateObject private var clipboard = ClipboardStore()
    @StateObject private var router = HaloRouter.shared
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage("halo.keyboardGuideShown") private var keyboardGuideShown = false
    @State private var showingKeyboardGuide = false

    var body: some Scene {
        WindowGroup {
            ZStack(alignment: .bottom) {
                Group {
                    switch router.selectedTab {
                    case 0:
                        StoreView()
                    case 1:
                        ClipboardView()
                    case 2:
                        SubscriptionsView()
                    default:
                        ToolboxView()
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .animation(OrbitMotion.exit, value: router.selectedTab)

                if router.activeTool == nil {
                    FloatingGlassTabBar(selection: $router.selectedTab)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .background { OrbitBackground() }
            .animation(OrbitMotion.exit, value: router.activeTool == nil)
            .sheet(isPresented: $showingKeyboardGuide) {
                KeyboardGuideView {
                    keyboardGuideShown = true
                    showingKeyboardGuide = false
                }
                .haloSheet()
            }
            .onChange(of: scenePhase) { _, phase in
                if phase == .active { clipboard.syncFromPasteboard() }
            }
            .onChange(of: router.pendingClipboardSync) { _, pending in
                guard pending else { return }
                router.pendingClipboardSync = false
                clipboard.syncFromPasteboard(force: true)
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
            .environmentObject(clipboard)
            .preferredColorScheme(.light)
        }
    }
}

/// 首次打开引导：添加剪贴板键盘（Clay 编辑排版 + Liquid Glass 步卡）
struct KeyboardGuideView: View {
    var onDone: () -> Void

    var body: some View {
        ScrollView {
            VStack(spacing: OrbitSpace.lg) {
                OrbitHero(size: 72)
                    .padding(.top, OrbitSpace.lg)

                VStack(spacing: 6) {
                    MicroLabel(text: "Halo / Quick Setup", color: OrbitColor.primary)
                    Text("添加剪贴板键盘")
                        .font(OrbitType.pageTitle)
                        .tracking(-0.8)
                        .foregroundStyle(OrbitColor.text)
                    Text("复制内容后，切到 Halo 键盘自动收录并一键上屏。")
                        .font(.system(size: 14))
                        .foregroundStyle(OrbitColor.muted)
                        .multilineTextAlignment(.center)
                }

                VStack(alignment: .leading, spacing: 14) {
                    guideRow("01", "打开系统 设置 → 通用 → 键盘 → 键盘")
                    guideRow("02", "添加新键盘，选择「Halo 剪贴板」")
                    guideRow("03", "点 Halo 剪贴板，开启「允许完全访问」")
                    guideRow("04", "在 设置 → Halo 中将「从其他 App 粘贴」设为允许")
                }
                .glassCard()

                VStack(spacing: OrbitSpace.sm) {
                    Button {
                        if let url = URL(string: UIApplication.openSettingsURLString) {
                            UIApplication.shared.open(url)
                        }
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "gearshape.fill")
                                .font(.system(size: 14, weight: .bold))
                            Text("去系统设置添加")
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(OrbitButtonStyle(prominent: true))

                    Button("稍后再说") { onDone() }
                        .buttonStyle(OrbitButtonStyle())
                        .frame(maxWidth: .infinity)
                }
            }
            .padding(.horizontal, OrbitSpace.lg)
            .padding(.bottom, OrbitSpace.xl)
        }
        .background { OrbitBackground() }
    }

    private func guideRow(_ number: String, _ text: String) -> some View {
        HStack(spacing: 12) {
            Text(number)
                .font(.system(size: 11, weight: .bold))
                .monospacedDigit()
                .foregroundStyle(OrbitColor.primary)
                .frame(width: 28, height: 28)
                .background(Circle().fill(OrbitColor.primarySoft))
                .overlay { Circle().strokeBorder(OrbitColor.primary.opacity(0.22), lineWidth: 1) }
            Text(text)
                .font(.system(size: 14.5))
                .foregroundStyle(OrbitColor.text)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
    }
}
