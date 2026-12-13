import SwiftUI

/// 光环 Halo 设计系统 v3.0 —— Liquid Glass × Clay
///
/// 融合两大设计语言：
/// 1. Liquid Glass UI（动作驱动玻璃组件）：
///    - Press（按压膨胀 swell）、Merge（异步/完成态形变融合）、Travel（透镜指示器平滑滑动）、
///      Hold（带高光光学边缘的磨砂玻璃卡片）、Share（胶囊按钮组聚合容器）
/// 2. Clay.global（编辑级视觉与呼吸感排版）：
///    - 柔和有机的 MeshGradient 浅色瓷白画布、超大号等宽数字主锚点、紧凑页眉、奢侈留白、
///      模块化不对称卡片、零堆砌的信息层级

// MARK: - 色彩令牌

enum OrbitColor {
    // 画布与表面：瓷白浅底 + 透明玻璃层
    static let background   = Color(red: 0xF5 / 255, green: 0xF7 / 255, blue: 0xFB / 255) // #F5F7FB
    static let surface1     = Color.white
    static let surface2     = Color(red: 0xEE / 255, green: 0xF2 / 255, blue: 0xF8 / 255) // #EEF2F8
    static let surface3     = Color(red: 0xE2 / 255, green: 0xE8 / 255, blue: 0xF3 / 255) // #E2E8F3
    static let lavenderSoft = Color(red: 0xEC / 255, green: 0xEE / 255, blue: 0xFC / 255) // #ECEEFC

    // 发丝描边与光学边缘
    static let line  = Color(red: 0xE2 / 255, green: 0xE7 / 255, blue: 0xF0 / 255) // #E2E7F0
    static let line2 = Color(red: 0xD0 / 255, green: 0xD8 / 255, blue: 0xE6 / 255) // #D0D8E6
    static let line3 = Color(red: 0xB4 / 255, green: 0xBF / 255, blue: 0xD4 / 255) // #B4BFD4

    // 文字阶梯：深石板墨色（非纯黑）
    static let text      = Color(red: 0x17 / 255, green: 0x1B / 255, blue: 0x26 / 255) // #171B26
    static let highlight = Color(red: 0x25 / 255, green: 0x63 / 255, blue: 0xEB / 255) // #2563EB 光环蓝
    static let muted     = Color(red: 0x56 / 255, green: 0x60 / 255, blue: 0x72 / 255) // #566072
    static let dim       = Color(red: 0x88 / 255, green: 0x92 / 255, blue: 0xA4 / 255) // #8892A4

    // 语义状态色：一色一义
    static let primary     = highlight
    static let primarySoft = Color(red: 0xE6 / 255, green: 0xEE / 255, blue: 0xFF / 255) // #E6EEFF
    static let success     = Color(red: 0x16 / 255, green: 0xA3 / 255, blue: 0x4A / 255) // #16A34A
    static let warning     = Color(red: 0xEA / 255, green: 0x58 / 255, blue: 0x0C / 255) // #EA580C
    static let danger      = Color(red: 0xDC / 255, green: 0x26 / 255, blue: 0x26 / 255) // #DC2626
}

// MARK: - 字体 / 间距 / 圆角令牌

enum OrbitType {
    static let heroDisplay = Font.system(size: 44, weight: .bold, design: .rounded)
    static let display     = Font.system(size: 34, weight: .bold, design: .rounded)
    static let pageTitle   = Font.system(size: 30, weight: .bold)
    static let title       = Font.system(size: 22, weight: .bold)
    static let headline    = Font.system(size: 16.5, weight: .semibold)
    static let body        = Font.system(size: 15)
    static let caption     = Font.system(size: 12.5)
    static let micro       = Font.system(size: 10.5, weight: .semibold)
}

enum OrbitSpace {
    static let xs: CGFloat  = 4
    static let sm: CGFloat  = 8    // 行内控件最小间距（防熔合）
    static let md: CGFloat  = 12
    static let lg: CGFloat  = 16
    static let xl: CGFloat  = 24
    static let xxl: CGFloat = 36
    static let dockClearance: CGFloat = 104
}

enum OrbitRadius {
    static let chip: CGFloat = 12
    static let card: CGFloat = 22
    static let hero: CGFloat = 28
}

// MARK: - 动效令牌（物理弹簧 × Liquid Glass）

enum OrbitMotion {
    static let press = Animation.spring(response: 0.26, dampingFraction: 0.56) // Press swell
    static let slide = Animation.spring(response: 0.38, dampingFraction: 0.78) // Travel 透镜滑动
    static let enter = Animation.spring(response: 0.44, dampingFraction: 0.82) // Blur Fade 入场
    static let exit  = Animation.spring(response: 0.28, dampingFraction: 0.86) // 关闭快于打开
    static let morph = Animation.spring(response: 0.46, dampingFraction: 0.72) // Merge 状态融合
}

// MARK: - Clay 有机浅色 Mesh 背景（让玻璃产生细腻折射层次）

struct OrbitBackground: View {
    var body: some View {
        ZStack {
            MeshGradient(
                width: 3,
                height: 3,
                points: [
                    SIMD2<Float>(0.0, 0.0), SIMD2<Float>(0.5, 0.0), SIMD2<Float>(1.0, 0.0),
                    SIMD2<Float>(0.0, 0.5), SIMD2<Float>(0.55, 0.42), SIMD2<Float>(1.0, 0.5),
                    SIMD2<Float>(0.0, 1.0), SIMD2<Float>(0.5, 1.0), SIMD2<Float>(1.0, 1.0)
                ],
                colors: [
                    OrbitColor.background,
                    OrbitColor.primarySoft.opacity(0.85),
                    OrbitColor.lavenderSoft.opacity(0.75),
                    Color.white,
                    OrbitColor.surface2,
                    OrbitColor.primarySoft.opacity(0.45),
                    OrbitColor.surface2,
                    OrbitColor.background,
                    Color.white
                ]
            )
            Circle()
                .fill(OrbitColor.primarySoft.opacity(0.55))
                .frame(width: 320, height: 320)
                .blur(radius: 110)
                .offset(x: 110, y: -280)
            Circle()
                .fill(OrbitColor.lavenderSoft.opacity(0.7))
                .frame(width: 260, height: 260)
                .blur(radius: 100)
                .offset(x: -130, y: 240)
        }
        .ignoresSafeArea()
    }
}

// MARK: - 微标签、编号分节与编辑页眉

struct MicroLabel: View {
    let text: String
    var color: Color = OrbitColor.muted

    var body: some View {
        Text(text.uppercased())
            .font(OrbitType.micro)
            .tracking(1.6)
            .foregroundStyle(color)
    }
}

struct SectionHeader: View {
    let index: String
    let title: String
    var trailing: String? = nil

    var body: some View {
        HStack(spacing: OrbitSpace.sm) {
            Text("[\(index)]")
                .font(.system(size: 11, weight: .semibold))
                .monospacedDigit()
                .foregroundStyle(OrbitColor.primary)
            Text(title)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(OrbitColor.text)
            Rectangle()
                .fill(OrbitColor.line2.opacity(0.7))
                .frame(height: 1)
            if let trailing {
                Text(trailing)
                    .font(.system(size: 11))
                    .monospacedDigit()
                    .foregroundStyle(OrbitColor.dim)
            }
        }
        .padding(.bottom, 2)
        .accessibilityElement(children: .combine)
    }
}

struct PageHeader<Trailing: View>: View {
    let eyebrow: String
    let title: String
    @ViewBuilder var trailing: () -> Trailing

    var body: some View {
        HStack(alignment: .center, spacing: OrbitSpace.md) {
            VStack(alignment: .leading, spacing: 3) {
                MicroLabel(text: eyebrow, color: OrbitColor.primary)
                Text(title)
                    .font(OrbitType.pageTitle)
                    .tracking(-0.9)
                    .foregroundStyle(OrbitColor.text)
                    .lineLimit(1)
            }
            Spacer(minLength: OrbitSpace.sm)
            trailing()
        }
        .padding(.horizontal, OrbitSpace.lg)
        .padding(.top, OrbitSpace.md)
        .padding(.bottom, OrbitSpace.md)
    }
}

extension PageHeader where Trailing == EmptyView {
    init(eyebrow: String, title: String) {
        self.init(eyebrow: eyebrow, title: title) { EmptyView() }
    }
}

/// 圆形玻璃图标动作钮（Press 膨胀）
struct CircleActionButton: View {
    let systemImage: String
    var prominent = false
    var label: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(prominent ? Color.white : OrbitColor.text)
                .frame(width: 42, height: 42)
                .background {
                    if prominent {
                        Circle().fill(OrbitColor.primary)
                    } else {
                        Circle()
                            .fill(.ultraThinMaterial)
                            .overlay(Circle().fill(Color.white.opacity(0.55)))
                    }
                }
                .overlay {
                    Circle().strokeBorder(
                        LinearGradient(
                            colors: [
                                Color.white.opacity(prominent ? 0.45 : 0.95),
                                OrbitColor.line2.opacity(prominent ? 0.1 : 0.65)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1
                    )
                }
                .shadow(
                    color: prominent
                        ? OrbitColor.primary.opacity(0.28)
                        : Color(red: 0.10, green: 0.16, blue: 0.30).opacity(0.08),
                    radius: prominent ? 12 : 10,
                    y: 4
                )
        }
        .buttonStyle(OrbitCardButtonStyle())
        .accessibilityLabel(label)
    }
}

// MARK: - 动作驱动 Liquid Glass 组件（Share / Travel / Merge / Hold / Dock）

/// Share：将一组关联头部操作收纳进同一个半透明磨砂胶囊中
struct GlassButtonGroup<Content: View>: View {
    @ViewBuilder var content: () -> Content

    var body: some View {
        HStack(spacing: OrbitSpace.sm) {
            content()
        }
        .padding(4)
        .background {
            Capsule()
                .fill(.ultraThinMaterial)
                .overlay(Capsule().fill(Color.white.opacity(0.5)))
        }
        .overlay {
            Capsule().strokeBorder(
                LinearGradient(
                    colors: [Color.white.opacity(0.95), OrbitColor.line2.opacity(0.65)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ),
                lineWidth: 1
            )
        }
        .shadow(color: Color(red: 0.10, green: 0.16, blue: 0.30).opacity(0.07), radius: 10, y: 4)
    }
}

/// Travel：分段透镜导航（白色液态玻璃滑块通过 matchedGeometryEffect 顺滑滑行）
struct GlassTabs<Option: Hashable>: View {
    let options: [Option]
    @Binding var selection: Option
    let title: (Option) -> String
    @Namespace private var lensNamespace

    var body: some View {
        HStack(spacing: 4) {
            ForEach(options, id: \.self) { option in
                let isSelected = option == selection
                Button {
                    withAnimation(OrbitMotion.slide) {
                        selection = option
                    }
                } label: {
                    Text(title(option))
                        .font(.system(size: 13, weight: isSelected ? .bold : .semibold))
                        .foregroundStyle(isSelected ? OrbitColor.text : OrbitColor.muted)
                        .frame(maxWidth: .infinity)
                        .frame(height: 34)
                        .background {
                            if isSelected {
                                Capsule()
                                    .fill(Color.white.opacity(0.92))
                                    .overlay {
                                        Capsule().strokeBorder(Color.white, lineWidth: 1)
                                    }
                                    .shadow(
                                        color: Color(red: 0.10, green: 0.16, blue: 0.30).opacity(0.08),
                                        radius: 6,
                                        y: 2
                                    )
                                    .matchedGeometryEffect(id: "glass-tabs-lens", in: lensNamespace)
                            }
                        }
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(4)
        .background {
            Capsule()
                .fill(.ultraThinMaterial)
                .overlay(Capsule().fill(OrbitColor.surface2.opacity(0.65)))
        }
        .overlay {
            Capsule().strokeBorder(
                LinearGradient(
                    colors: [Color.white.opacity(0.85), OrbitColor.line2.opacity(0.65)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ),
                lineWidth: 1
            )
        }
    }
}

/// Merge：按压膨胀并在完成态丝滑融合为成功状态的胶囊按钮
struct GlassActionButton: View {
    let title: String
    let systemImage: String
    var successTitle: String = "已完成"
    var successSystemImage: String = "checkmark"
    var isSuccess: Bool = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: isSuccess ? successSystemImage : systemImage)
                    .font(.system(size: 13, weight: .bold))
                    .contentTransition(.symbolEffect(.replace))
                Text(isSuccess ? successTitle : title)
                    .font(.system(size: 13.5, weight: .bold))
            }
            .foregroundStyle(Color.white)
            .frame(maxWidth: .infinity)
            .frame(height: 42)
            .background {
                Capsule().fill(isSuccess ? OrbitColor.success : OrbitColor.primary)
            }
            .overlay {
                Capsule().strokeBorder(Color.white.opacity(0.28), lineWidth: 1)
            }
            .shadow(
                color: (isSuccess ? OrbitColor.success : OrbitColor.primary).opacity(0.26),
                radius: 10,
                y: 4
            )
        }
        .buttonStyle(OrbitCardButtonStyle())
        .animation(OrbitMotion.morph, value: isSuccess)
    }
}

/// 悬浮液态玻璃底部 Dock（Travel 透镜切换 4 个主页面）
struct FloatingGlassTabBar: View {
    @Binding var selection: Int
    @Namespace private var dockNamespace

    private let tabs: [(tag: Int, title: String, icon: String)] = [
        (0, "账号", "person.crop.circle"),
        (1, "剪贴板", "doc.on.clipboard"),
        (2, "订阅", "calendar.badge.clock"),
        (3, "工具", "square.grid.2x2")
    ]

    var body: some View {
        HStack(spacing: 4) {
            ForEach(tabs, id: \.tag) { tab in
                let active = selection == tab.tag
                Button {
                    withAnimation(OrbitMotion.slide) {
                        selection = tab.tag
                    }
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: tab.icon)
                            .font(.system(size: 14, weight: active ? .bold : .semibold))
                        Text(tab.title)
                            .font(.system(size: 12, weight: active ? .bold : .semibold))
                            .lineLimit(1)
                    }
                    .foregroundStyle(active ? OrbitColor.primary : OrbitColor.muted)
                    .frame(maxWidth: .infinity)
                    .frame(height: 44)
                    .background {
                        if active {
                            Capsule()
                                .fill(Color.white.opacity(0.92))
                                .overlay {
                                    Capsule().strokeBorder(
                                        LinearGradient(
                                            colors: [Color.white, OrbitColor.primary.opacity(0.18)],
                                            startPoint: .topLeading,
                                            endPoint: .bottomTrailing
                                        ),
                                        lineWidth: 1
                                    )
                                }
                                .shadow(
                                    color: OrbitColor.primary.opacity(0.14),
                                    radius: 10,
                                    y: 3
                                )
                                .matchedGeometryEffect(id: "floating-dock-lens", in: dockNamespace)
                        }
                    }
                    .contentShape(Capsule())
                }
                .buttonStyle(OrbitCardButtonStyle())
            }
        }
        .padding(6)
        .background {
            Capsule()
                .fill(.ultraThinMaterial)
                .overlay(Capsule().fill(Color.white.opacity(0.55)))
        }
        .overlay {
            Capsule().strokeBorder(
                LinearGradient(
                    colors: [Color.white.opacity(0.95), OrbitColor.line2.opacity(0.7)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ),
                lineWidth: 1
            )
        }
        .shadow(color: Color(red: 0.08, green: 0.14, blue: 0.28).opacity(0.12), radius: 22, y: 8)
        .padding(.horizontal, OrbitSpace.lg)
        .padding(.bottom, 8)
    }
}

/// 表单玻璃输入容器（取代系统原生 Form 白块）
struct GlassInputContainer<Content: View>: View {
    let label: String
    var trailingHint: String? = nil
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                MicroLabel(text: label, color: OrbitColor.muted)
                Spacer()
                if let trailingHint {
                    Text(trailingHint)
                        .font(.system(size: 11.5))
                        .foregroundStyle(OrbitColor.dim)
                }
            }
            content()
                .font(OrbitType.body)
                .foregroundStyle(OrbitColor.text)
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
                .background {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(Color.white.opacity(0.82))
                }
                .overlay {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(OrbitColor.line2.opacity(0.85), lineWidth: 1)
                }
        }
        .glassCard(cornerRadius: OrbitRadius.card, padding: OrbitSpace.lg)
    }
}

/// Clay Hero 摘要卡
struct ClayHeroCard<Content: View>: View {
    @ViewBuilder var content: () -> Content

    var body: some View {
        content()
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                RoundedRectangle(cornerRadius: OrbitRadius.hero, style: .continuous)
                    .fill(.ultraThinMaterial)
                    .overlay {
                        RoundedRectangle(cornerRadius: OrbitRadius.hero, style: .continuous)
                            .fill(
                                LinearGradient(
                                    colors: [
                                        Color.white.opacity(0.82),
                                        OrbitColor.primarySoft.opacity(0.38)
                                    ],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                    }
            }
            .overlay {
                RoundedRectangle(cornerRadius: OrbitRadius.hero, style: .continuous)
                    .strokeBorder(
                        LinearGradient(
                            colors: [
                                Color.white.opacity(0.98),
                                OrbitColor.primary.opacity(0.22),
                                OrbitColor.line2.opacity(0.65)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1.2
                    )
            }
            .shadow(color: OrbitColor.primary.opacity(0.08), radius: 20, y: 8)
            .shadow(color: Color(red: 0.10, green: 0.16, blue: 0.30).opacity(0.05), radius: 8, y: 2)
    }
}

// MARK: - 主视觉光环（唯一记忆点，液态玻璃环 + 蓝卫星点）

struct OrbitHero: View {
    var size: CGFloat = 82
    @State private var appeared = false
    @State private var breathing = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var ringGradient: AngularGradient {
        AngularGradient(
            colors: [
                OrbitColor.line3,
                Color.white,
                OrbitColor.primarySoft,
                OrbitColor.primary.opacity(0.65),
                Color.white,
                OrbitColor.line3
            ],
            center: .center,
            startAngle: .degrees(-135),
            endAngle: .degrees(225)
        )
    }

    var body: some View {
        ZStack {
            Circle()
                .fill(OrbitColor.primarySoft.opacity(0.75))
                .frame(width: size * 1.4, height: size * 1.4)
                .blur(radius: 40)
            Circle()
                .trim(from: 0.045, to: 0.965)
                .stroke(ringGradient, style: StrokeStyle(lineWidth: size * 0.20, lineCap: .round))
                .frame(width: size, height: size)
                .rotationEffect(.degrees(-38))
                .shadow(color: OrbitColor.primary.opacity(0.18), radius: 20, y: 10)
            Circle()
                .trim(from: 0.58, to: 0.86)
                .stroke(Color.white.opacity(0.92), style: StrokeStyle(lineWidth: size * 0.045, lineCap: .round))
                .frame(width: size * 1.10, height: size * 1.10)
                .rotationEffect(.degrees(-38))
                .blur(radius: 1.2)
            Circle()
                .fill(OrbitColor.primary)
                .frame(width: 13, height: 13)
                .shadow(color: OrbitColor.primary.opacity(0.35), radius: 8)
                .offset(x: size * 0.50, y: -size * 0.34)
            Circle()
                .fill(OrbitColor.dim)
                .frame(width: 6, height: 6)
                .offset(x: -size * 0.58, y: size * 0.30)
        }
        .frame(width: size * 1.55, height: size * 1.40)
        .scaleEffect(appeared ? (breathing ? 1.035 : 1) : 0.88)
        .opacity(appeared ? 1 : 0)
        .onAppear {
            withAnimation(OrbitMotion.enter) { appeared = true }
            if !reduceMotion {
                withAnimation(.easeInOut(duration: 2.6).repeatForever(autoreverses: true)) {
                    breathing = true
                }
            }
        }
        .accessibilityHidden(true)
    }
}

struct OrbitEmptyState<Action: View>: View {
    let eyebrow: String
    let headline: String
    let message: String
    @ViewBuilder var action: () -> Action

    var body: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 24)
            OrbitHero()
            MicroLabel(text: eyebrow, color: OrbitColor.primary)
                .padding(.top, OrbitSpace.lg)
            Text(headline)
                .font(.system(size: 24, weight: .bold))
                .tracking(-0.5)
                .foregroundStyle(OrbitColor.text)
                .multilineTextAlignment(.center)
                .padding(.top, 8)
            Text(message)
                .font(.system(size: 14))
                .foregroundStyle(OrbitColor.muted)
                .multilineTextAlignment(.center)
                .lineSpacing(4)
                .padding(.top, 8)
                .padding(.horizontal, OrbitSpace.xxl)
            action()
                .padding(.top, OrbitSpace.xl)
            Spacer(minLength: OrbitSpace.dockClearance)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

extension OrbitEmptyState where Action == EmptyView {
    init(eyebrow: String, headline: String, message: String) {
        self.init(eyebrow: eyebrow, headline: headline, message: message) { EmptyView() }
    }
}

// MARK: - 状态胶囊（Flow：图标 + 文字双通道）

struct StatusPill: View {
    let text: String
    var systemImage: String? = nil
    var color: Color = OrbitColor.primary
    var filled = false

    var body: some View {
        HStack(spacing: 4) {
            if let systemImage {
                Image(systemName: systemImage)
                    .font(.system(size: 10, weight: .bold))
            }
            Text(text)
                .font(.system(size: 11, weight: .bold))
        }
        .foregroundStyle(filled ? Color.white : color)
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background {
            Capsule()
                .fill(filled ? color : color.opacity(0.12))
                .overlay {
                    if !filled {
                        Capsule().strokeBorder(color.opacity(0.22), lineWidth: 1)
                    }
                }
        }
    }
}

// MARK: - 计数环

struct CountRing: View {
    let fraction: Double
    var size: CGFloat = 52
    var lineWidth: CGFloat = 4

    private var clamped: Double { min(max(fraction, 0), 1) }

    var body: some View {
        ZStack {
            Circle().stroke(OrbitColor.surface3, lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: clamped)
                .stroke(OrbitColor.primary, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
            HStack(spacing: 0) {
                Text("\(Int((clamped * 100).rounded()))")
                    .font(.system(size: size * 0.30, weight: .bold))
                    .monospacedDigit()
                    .foregroundStyle(OrbitColor.text)
                    .contentTransition(.numericText(value: clamped * 100))
                Text("%")
                    .font(.system(size: size * 0.16, weight: .semibold))
                    .foregroundStyle(OrbitColor.muted)
            }
        }
        .frame(width: size, height: size)
        .animation(OrbitMotion.slide, value: clamped)
        .accessibilityLabel("下载进度 \(Int((clamped * 100).rounded()))%")
    }
}

// MARK: - 按钮样式

struct OrbitButtonStyle: ButtonStyle {
    var prominent = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 14, weight: .semibold))
            .monospacedDigit()
            .foregroundStyle(prominent ? Color.white : OrbitColor.text)
            .padding(.horizontal, 20)
            .frame(height: 42)
            .background {
                if prominent {
                    Capsule().fill(OrbitColor.primary)
                } else {
                    Capsule()
                        .fill(.ultraThinMaterial)
                        .overlay(Capsule().fill(Color.white.opacity(0.65)))
                }
            }
            .overlay {
                Capsule().strokeBorder(
                    prominent ? Color.white.opacity(0.25) : OrbitColor.line2,
                    lineWidth: 1
                )
            }
            .shadow(
                color: prominent
                    ? OrbitColor.primary.opacity(0.28)
                    : Color(red: 0.10, green: 0.16, blue: 0.30).opacity(0.06),
                radius: 10,
                y: 4
            )
            .scaleEffect(configuration.isPressed && !reduceMotion ? 1.04 : 1)
            .opacity(configuration.isPressed ? 0.88 : 1)
            .animation(OrbitMotion.press, value: configuration.isPressed)
    }
}

struct OrbitCardButtonStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.98 : 1)
            .opacity(configuration.isPressed ? 0.92 : 1)
            .animation(OrbitMotion.press, value: configuration.isPressed)
    }
}

// MARK: - 搜索栏（Liquid Glass 胶囊 + 清除液滴）

struct HaloSearchField: View {
    let placeholder: String
    @Binding var text: String
    var onSubmit: (() -> Void)? = nil
    @FocusState private var focused: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: OrbitSpace.sm) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(focused ? OrbitColor.primary : OrbitColor.muted)
            TextField(placeholder, text: $text)
                .font(.system(size: 15.5))
                .foregroundStyle(OrbitColor.text)
                .submitLabel(.search)
                .focused($focused)
                .onSubmit { onSubmit?() }
                .autocorrectionDisabled()
            if !text.isEmpty {
                Button { withAnimation(OrbitMotion.exit) { text = "" } } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 17))
                        .foregroundStyle(OrbitColor.dim)
                }
                .buttonStyle(OrbitCardButtonStyle())
                .transition(.scale(scale: 0.4).combined(with: .opacity))
                .accessibilityLabel("清除搜索")
            }
        }
        .padding(.horizontal, 16)
        .frame(height: 46)
        .background {
            Capsule()
                .fill(.ultraThinMaterial)
                .overlay(Capsule().fill(Color.white.opacity(focused ? 0.85 : 0.65)))
        }
        .overlay {
            Capsule().strokeBorder(
                focused
                    ? OrbitColor.primary.opacity(0.65)
                    : Color.white.opacity(0.95),
                lineWidth: focused ? 1.5 : 1
            )
        }
        .shadow(
            color: focused
                ? OrbitColor.primary.opacity(0.16)
                : Color(red: 0.10, green: 0.16, blue: 0.30).opacity(0.06),
            radius: focused ? 16 : 10,
            y: 3
        )
        .scaleEffect(focused && !reduceMotion ? 1.012 : 1)
        .animation(OrbitMotion.press, value: focused)
        .animation(OrbitMotion.slide, value: text.isEmpty)
    }
}

// MARK: - Hold 玻璃卡面与视图扩展

extension View {
    /// Hold 内容卡：磨砂玻璃材质 + 白色高光光学斜切边框 + 柔和浮影
    func glassCard(cornerRadius: CGFloat = OrbitRadius.card,
                   padding: CGFloat = OrbitSpace.lg) -> some View {
        self
            .padding(padding)
            .background {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(.ultraThinMaterial)
                    .overlay {
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                            .fill(Color.white.opacity(0.62))
                    }
            }
            .overlay {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(
                        LinearGradient(
                            colors: [
                                Color.white.opacity(0.95),
                                Color.white.opacity(0.32),
                                OrbitColor.line2.opacity(0.62)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1
                    )
            }
            .shadow(color: Color(red: 0.10, green: 0.16, blue: 0.32).opacity(0.06), radius: 14, y: 5)
    }

    /// 当前态玻璃卡：冰蓝折射底 + 光环蓝高亮边框
    func currentCard(cornerRadius: CGFloat = OrbitRadius.card) -> some View {
        self
            .background {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(.ultraThinMaterial)
                    .overlay {
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                            .fill(
                                LinearGradient(
                                    colors: [
                                        OrbitColor.primarySoft.opacity(0.85),
                                        Color.white.opacity(0.68)
                                    ],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                    }
            }
            .overlay {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(
                        LinearGradient(
                            colors: [
                                Color.white.opacity(0.95),
                                OrbitColor.primary.opacity(0.55)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1.5
                    )
            }
            .shadow(color: OrbitColor.primary.opacity(0.15), radius: 16, y: 6)
    }

    /// Blur Fade 错峰入场
    func staggerIn(index: Int, appeared: Bool) -> some View {
        modifier(BlurFadeIn(index: index, appeared: appeared))
    }

    func horizontalEdgeFade() -> some View {
        mask {
            LinearGradient(
                stops: [
                    .init(color: .clear, location: 0),
                    .init(color: .black, location: 0.035),
                    .init(color: .black, location: 0.965),
                    .init(color: .clear, location: 1)
                ],
                startPoint: .leading,
                endPoint: .trailing
            )
        }
    }

    func haloSheet() -> some View {
        self
            .presentationDetents([.medium, .large])
            .presentationDragIndicator(.visible)
            .presentationCornerRadius(30)
    }
}

private struct BlurFadeIn: ViewModifier {
    let index: Int
    let appeared: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .opacity(appeared ? 1 : 0)
            .offset(y: appeared || reduceMotion ? 0 : 14)
            .blur(radius: appeared || reduceMotion ? 0 : 6)
            .animation(
                reduceMotion
                    ? .easeOut(duration: 0.15)
                    : OrbitMotion.enter.delay(Double(min(index, 10)) * 0.045),
                value: appeared
            )
    }
}

struct SkeletonRow: View {
    @State private var phase = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: OrbitSpace.md) {
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .fill(OrbitColor.surface3)
                .frame(width: 56, height: 56)
            VStack(alignment: .leading, spacing: 8) {
                Capsule().fill(OrbitColor.surface3).frame(width: 150, height: 13)
                Capsule().fill(OrbitColor.surface2).frame(width: 90, height: 11)
            }
            Spacer()
            Capsule().fill(OrbitColor.surface3).frame(width: 64, height: 32)
        }
        .padding(12)
        .opacity(phase ? 0.55 : 1)
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 0.9).repeatForever(autoreverses: true)) {
                phase = true
            }
        }
        .accessibilityHidden(true)
    }
}

struct GlassHeaderBackground: ViewModifier {
    let scrolled: Bool

    func body(content: Content) -> some View {
        content
            .background {
                Rectangle()
                    .fill(.ultraThinMaterial)
                    .opacity(scrolled ? 1 : 0)
                    .overlay(alignment: .bottom) {
                        Rectangle()
                            .fill(OrbitColor.line.opacity(0.85))
                            .frame(height: 1)
                            .opacity(scrolled ? 1 : 0)
                    }
                    .ignoresSafeArea(edges: .top)
            }
            .animation(OrbitMotion.exit, value: scrolled)
    }
}

extension View {
    func glassHeader(scrolled: Bool) -> some View {
        modifier(GlassHeaderBackground(scrolled: scrolled))
    }

    func orbitListStyle() -> some View {
        self
            .scrollContentBackground(.hidden)
            .background { OrbitBackground() }
    }

    func orbitRow() -> some View {
        self
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
            .listRowInsets(EdgeInsets(top: 5, leading: OrbitSpace.lg, bottom: 5, trailing: OrbitSpace.lg))
    }
}
