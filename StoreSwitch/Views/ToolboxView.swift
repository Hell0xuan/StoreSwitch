import SwiftUI

private struct ToolboxEntry: Identifiable {
    let id: HaloToolRoute
    let title: String
    let subtitle: String
    let icon: String
    let tint: Color
}

/// 统一「工具」入口页：2 列模块化 Liquid Glass 卡片 + iPhone 操作按钮联动引导。
struct ToolboxView: View {
    @ObservedObject private var router = HaloRouter.shared
    @State private var scrolled = false
    @State private var appeared = false

    private let tools: [ToolboxEntry] = [
        ToolboxEntry(
            id: .dualCamera,
            title: "前后双摄",
            subtitle: "画中画 & 分屏同录",
            icon: "video.badge.plus",
            tint: OrbitColor.primary
        ),
        ToolboxEntry(
            id: .focusRing,
            title: "专注光环",
            subtitle: "番茄钟 · 倒数日 · 小组件",
            icon: "timer",
            tint: OrbitColor.warning
        ),
        ToolboxEntry(
            id: .mediaTools,
            title: "图片与实况",
            subtitle: "长截图拼接 · Live 抽帧",
            icon: "photo.on.rectangle.angled",
            tint: OrbitColor.success
        ),
        ToolboxEntry(
            id: .networkDiagnostics,
            title: "网络诊断",
            subtitle: "出口 IP · 延迟 · 局域网",
            icon: "network",
            tint: Color(red: 0x08 / 255, green: 0x91 / 255, blue: 0xB2 / 255)
        ),
        ToolboxEntry(
            id: .photoCleaner,
            title: "相册瘦身",
            subtitle: "大视频 · Vision 相似图",
            icon: "sparkles.rectangle.stack",
            tint: Color(red: 0x7C / 255, green: 0x3A / 255, blue: 0xED / 255)
        ),
        ToolboxEntry(
            id: .lanTransfer,
            title: "局域网快传",
            subtitle: "Windows ↔ iPhone 互传文件",
            icon: "arrow.left.arrow.right.circle.fill",
            tint: Color(red: 0x0D / 255, green: 0x94 / 255, blue: 0x88 / 255)
        )
    ]

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                PageHeader(eyebrow: "Halo / Toolbox", title: "工具") {
                    StatusPill(
                        text: "\(tools.count) 项工具",
                        systemImage: "sparkles",
                        color: OrbitColor.primary
                    )
                }
                .glassHeader(scrolled: scrolled)

                ScrollView {
                    VStack(alignment: .leading, spacing: OrbitSpace.lg) {
                        SectionHeader(index: "01", title: "本地工作台", trailing: "无需越狱")

                        LazyVGrid(
                            columns: [
                                GridItem(.flexible(), spacing: OrbitSpace.md),
                                GridItem(.flexible(), spacing: OrbitSpace.md)
                            ],
                            spacing: OrbitSpace.md
                        ) {
                            ForEach(Array(tools.enumerated()), id: \.element.id) { index, item in
                                toolCard(item)
                                    .staggerIn(index: index, appeared: appeared)
                            }
                        }

                        SectionHeader(index: "02", title: "操作按钮与小组件")

                        actionButtonCard
                    }
                    .padding(.horizontal, OrbitSpace.lg)
                    .padding(.top, OrbitSpace.xs)
                    .padding(.bottom, OrbitSpace.dockClearance)
                }
                .onScrollGeometryChange(for: Bool.self) { $0.contentOffset.y > 16 } action: { _, v in
                    scrolled = v
                }
            }
            .background { OrbitBackground() }
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(item: $router.activeTool) { tool in
                switch tool {
                case .dualCamera:
                    DualCameraView()
                case .focusRing:
                    FocusRingView()
                case .mediaTools:
                    MediaToolsView()
                case .networkDiagnostics:
                    NetworkDiagnosticsView()
                case .photoCleaner:
                    PhotoCleanerView()
                case .lanTransfer:
                    LANTransferView()
                }
            }
            .onAppear {
                DispatchQueue.main.async {
                    withAnimation(OrbitMotion.enter) { appeared = true }
                }
            }
        }
    }

    private func toolCard(_ item: ToolboxEntry) -> some View {
        Button {
            router.activeTool = item.id
        } label: {
            VStack(alignment: .leading, spacing: OrbitSpace.md) {
                HStack {
                    Image(systemName: item.icon)
                        .font(.system(size: 18, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 42, height: 42)
                        .background(Circle().fill(item.tint))
                        .shadow(color: item.tint.opacity(0.28), radius: 8, y: 4)
                    Spacer()
                    Image(systemName: "arrow.up.right")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(OrbitColor.dim)
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text(item.title)
                        .font(OrbitType.headline)
                        .foregroundStyle(OrbitColor.text)
                        .lineLimit(1)
                    Text(item.subtitle)
                        .font(.system(size: 12))
                        .foregroundStyle(OrbitColor.muted)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 122, alignment: .topLeading)
            .glassCard()
        }
        .buttonStyle(OrbitCardButtonStyle())
    }

    private var actionButtonCard: some View {
        ClayHeroCard {
            VStack(alignment: .leading, spacing: OrbitSpace.sm) {
                HStack {
                    MicroLabel(text: "Action Button / App Intents", color: OrbitColor.primary)
                    Spacer()
                    StatusPill(text: "iPhone 16 Pro", systemImage: "iphone", color: OrbitColor.primary)
                }
                Text("绑定侧边操作按钮一键启动")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(OrbitColor.text)
                Text("打开系统 设置 → 操作按钮 → 快捷指令，即可将「启动前后双摄」「开始专注光环」「收录剪贴板」「打开网络诊断」绑定到侧边按键；长按桌面或锁屏还可添加 Halo 小组件。")
                    .font(.system(size: 13))
                    .foregroundStyle(OrbitColor.muted)
                    .lineSpacing(3)
            }
        }
    }
}
