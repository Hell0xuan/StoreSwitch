import SwiftUI

/// 光环 Halo 设计系统 v2.0 —— 多功能工作站
///
/// 互补搭配（design-language 技能）：
/// - DawnUI：微观令牌、弹簧微交互、仪器感、数字等宽、微标签宽字距
/// - Clay：宏观版式，一屏一个主张、大数字锚点、奢侈留白、空状态像作品页
/// - Clutch：编号式编辑排版 [01]、大数字→胶囊动作→明细三段、玻璃只给控件层
/// - 18 仓库：大胆只花一处（液态玻璃光环是唯一记忆点）、对比度优先灰阶、
///   状态不只靠颜色（图标+文字双通道）、组件状态表完整
/// - Liquid Glass：透镜选中 travel、按压膨胀 swell、清除液滴 pinch、
///   一行一高度（40/48）、按钮间距 ≥8 防熔合、关闭快于打开
///
/// 色彩（用户明确不喜欢黑色 → 去黑主导，互补彩色方案）：
/// 浅底 + 一个克制的语义主色「光环蓝」，只表「当前 / 主动作」一个含义；
/// 成功绿、临近橙、失败红语义化且全 App 不反转；文字深灰不用纯黑；
/// 其余全灰阶。去掉彩色后界面仍成立（检查清单 1）。

// MARK: - 色彩令牌

enum OrbitColor {
    // 底与表面：浅底灰阶梯（白占一半）
    static let background = Color(red: 0xF4 / 255, green: 0xF6 / 255, blue: 0xF9 / 255) // #F4F6F9 微蓝灰底，衬玻璃
    static let surface1 = Color.white                                                    // 卡片实色面
    static let surface2 = Color(red: 0xEE / 255, green: 0xF1 / 255, blue: 0xF6 / 255) // #EEF1F6 次级面
    static let surface3 = Color(red: 0xE3 / 255, green: 0xE8 / 255, blue: 0xF0 / 255) // #E3E8F0 控件槽
    // 发丝描边三档
    static let line  = Color(red: 0xE2 / 255, green: 0xE7 / 255, blue: 0xEF / 255)    // #E2E7EF
    static let line2 = Color(red: 0xD3 / 255, green: 0xDA / 255, blue: 0xE5 / 255)    // #D3DAE5
    static let line3 = Color(red: 0xB9 / 255, green: 0xC3 / 255, blue: 0xD4 / 255)    // #B9C3D4
    // 文字：深灰不用纯黑；正文/次要对比度 ≥4.5:1，弱档只给元信息
    static let text      = Color(red: 0x23 / 255, green: 0x27 / 255, blue: 0x2F / 255) // #23272F
    static let highlight = Color(red: 0x2F / 255, green: 0x6B / 255, blue: 0xFF / 255) // #2F6BFF 光环蓝：当前/主动作
    static let muted     = Color(red: 0x5C / 255, green: 0x66 / 255, blue: 0x73 / 255) // #5C6673
    static let dim       = Color(red: 0x8A / 255, green: 0x93 / 255, blue: 0xA1 / 255) // #8A93A1
    // 语义状态色：一色一义，全 App 不反转
    static let primary   = highlight
    static let primarySoft = Color(red: 0xE3 / 255, green: 0xEC / 255, blue: 0xFF / 255) // #E3ECFF 当前态浅蓝面
    static let success   = Color(red: 0x1D / 255, green: 0x9E / 255, blue: 0x62 / 255) // #1D9E62
    static let warning   = Color(red: 0xE8 / 255, green: 0x7A / 255, blue: 0x1E / 255) // #E87A1E 临近到期
    static let danger    = Color(red: 0xE0 / 255, green: 0x3E / 255, blue: 0x3E / 255) // #E03E3E
}

// MARK: - 字体 / 间距 / 圆角令牌

enum OrbitType {
    static let display  = Font.system(size: 34, weight: .bold)       // 大数字锚点
    static let title    = Font.system(size: 22, weight: .bold)       // 页标题
    static let headline = Font.system(size: 17, weight: .semibold)   // 卡片标题
    static let body     = Font.system(size: 15)
    static let caption  = Font.system(size: 12.5)
    static let micro    = Font.system(size: 10.5, weight: .semibold)
}

enum OrbitSpace {
    static let xs: CGFloat = 4
    static let sm: CGFloat = 8    // 行内控件间（防熔合下限）
    static let md: CGFloat = 12   // 行间
    static let lg: CGFloat = 16   // 面板内边距 / 页边距
    static let xl: CGFloat = 24   // 组间隙
    static let xxl: CGFloat = 36
}

enum OrbitRadius {
    static let chip: CGFloat = 10
    static let card: CGFloat = 18
    static let hero: CGFloat = 24
}

// MARK: - 动效令牌（DawnUI 弹簧 × Liquid Glass tempo quick）

enum OrbitMotion {
    static let press = Animation.spring(response: 0.28, dampingFraction: 0.55) // swell 膨胀回弹
    static let slide = Animation.spring(response: 0.42, dampingFraction: 0.78) // travel 透镜旅行
    static let enter = Animation.spring(response: 0.45, dampingFraction: 0.82) // Blur Fade 入场
    static let exit  = Animation.spring(response: 0.30, dampingFraction: 0.85) // 关闭快于打开
    static let morph = Animation.spring(response: 0.50, dampingFraction: 0.70) // 完成时刻状态 morph
}

// MARK: - 背景

struct OrbitBackground: View {
    var body: some View {
        ZStack {
            OrbitColor.background
            Circle()
                .fill(OrbitColor.primarySoft.opacity(0.85))
                .frame(width: 340, height: 340)
                .blur(radius: 110)
                .offset(x: 90, y: -300)
            Circle()
                .fill(Color.white.opacity(0.8))
                .frame(width: 280, height: 280)
                .blur(radius: 100)
                .offset(x: -130, y: -260)
        }
        .ignoresSafeArea()
    }
}

// MARK: - 微标签与编号分节

struct MicroLabel: View {
    let text: String
    var color: Color = OrbitColor.muted

    var body: some View {
        Text(text.uppercased())
            .font(OrbitType.micro)
            .tracking(1.4)
            .foregroundStyle(color)
    }
}

/// [01] 编号 + 标题 + 发丝线（Clutch 编辑排版）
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
                .fill(OrbitColor.line2)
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

// MARK: - 页头

struct PageHeader<Trailing: View>: View {
    let eyebrow: String
    let title: String
    @ViewBuilder var trailing: () -> Trailing

    var body: some View {
        HStack(alignment: .center, spacing: OrbitSpace.md) {
            VStack(alignment: .leading, spacing: 2) {
                MicroLabel(text: eyebrow, color: OrbitColor.primary)
                Text(title)
                    .font(OrbitType.title)
                    .tracking(-0.6)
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

/// 圆形图标动作钮（40 一行一高度）
struct CircleActionButton: View {
    let systemImage: String
    var prominent = false
    var label: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(prominent ? Color.white : OrbitColor.primary)
                .frame(width: 40, height: 40)
                .background(Circle().fill(prominent ? OrbitColor.primary : OrbitColor.primarySoft))
                .overlay { Circle().strokeBorder(OrbitColor.line2, lineWidth: 1) }
        }
        .buttonStyle(OrbitCardButtonStyle())
        .accessibilityLabel(label)
    }
}

// MARK: - 主视觉光环（唯一记忆点，浅色玻璃环 + 蓝卫星点）

struct OrbitHero: View {
    var size: CGFloat = 76
    @State private var appeared = false
    @State private var breathing = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var ringGradient: AngularGradient {
        AngularGradient(
            colors: [OrbitColor.line3, Color.white, OrbitColor.primarySoft,
                     OrbitColor.primary.opacity(0.55), Color.white, OrbitColor.line3],
            center: .center,
            startAngle: .degrees(-135),
            endAngle: .degrees(225))
    }

    var body: some View {
        ZStack {
            Circle()
                .fill(OrbitColor.primarySoft.opacity(0.7))
                .frame(width: size * 1.35, height: size * 1.35)
                .blur(radius: 40)
            Circle()
                .trim(from: 0.045, to: 0.965)
                .stroke(ringGradient,
                        style: StrokeStyle(lineWidth: size * 0.20, lineCap: .round))
                .frame(width: size, height: size)
                .rotationEffect(.degrees(-38))
                .shadow(color: OrbitColor.primary.opacity(0.18), radius: 20, y: 10)
            Circle()
                .trim(from: 0.58, to: 0.86)
                .stroke(Color.white.opacity(0.9),
                        style: StrokeStyle(lineWidth: size * 0.045, lineCap: .round))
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
            // 空状态光环呼吸：静止时极慢缩放，reduced-motion 时停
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
            OrbitHero()
            MicroLabel(text: eyebrow, color: OrbitColor.primary)
                .padding(.top, OrbitSpace.md)
            Text(headline)
                .font(OrbitType.headline)
                .foregroundStyle(OrbitColor.text)
                .multilineTextAlignment(.center)
                .padding(.top, 6)
            Text(message)
                .font(.system(size: 13))
                .foregroundStyle(OrbitColor.muted)
                .multilineTextAlignment(.center)
                .lineSpacing(3)
                .padding(.top, 6)
                .padding(.horizontal, OrbitSpace.xl)
            action()
                .padding(.top, OrbitSpace.lg)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, OrbitSpace.xl)
        .padding(.bottom, OrbitSpace.xl)
    }
}

extension OrbitEmptyState where Action == EmptyView {
    init(eyebrow: String, headline: String, message: String) {
        self.init(eyebrow: eyebrow, headline: headline, message: message) { EmptyView() }
    }
}

// MARK: - 状态胶囊（图标+文字双通道）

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
        .background(Capsule().fill(filled ? color : color.opacity(0.12)))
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
                .stroke(OrbitColor.primary,
                        style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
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

// MARK: - 按钮

struct OrbitButtonStyle: ButtonStyle {
    var prominent = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 14, weight: .semibold))
            .monospacedDigit()
            .foregroundStyle(prominent ? Color.white : OrbitColor.primary)
            .padding(.horizontal, 18)
            .frame(height: 40)
            .background {
                Capsule().fill(prominent ? OrbitColor.primary : OrbitColor.primarySoft)
            }
            .overlay {
                Capsule().strokeBorder(
                    prominent ? Color.clear : OrbitColor.line2, lineWidth: 1)
            }
            .shadow(color: prominent ? OrbitColor.primary.opacity(0.28) : .clear,
                    radius: 10, y: 4)
            .scaleEffect(configuration.isPressed && !reduceMotion ? 1.04 : 1)
            .opacity(configuration.isPressed ? 0.88 : 1)
            .animation(OrbitMotion.press, value: configuration.isPressed)
    }
}

struct OrbitCardButtonStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? 1.02 : 1)
            .opacity(configuration.isPressed ? 0.92 : 1)
            .animation(OrbitMotion.press, value: configuration.isPressed)
    }
}

// MARK: - 搜索栏（48 高，清除液滴）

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
                .foregroundStyle(OrbitColor.primary)
            TextField(placeholder, text: $text)
                .font(.system(size: 16))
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
        .padding(.horizontal, 14)
        .frame(height: 48)
        .background(Capsule().fill(OrbitColor.surface1))
        .overlay {
            Capsule().strokeBorder(
                focused ? OrbitColor.primary.opacity(0.65) : OrbitColor.line2,
                lineWidth: focused ? 1.5 : 1)
        }
        .shadow(color: OrbitColor.primary.opacity(focused ? 0.16 : 0.06),
                radius: focused ? 16 : 10, y: 3)
        // 聚焦膨胀 swell，失焦熔回
        .scaleEffect(focused && !reduceMotion ? 1.015 : 1)
        .animation(OrbitMotion.press, value: focused)
        .animation(OrbitMotion.slide, value: text.isEmpty)
    }
}

// MARK: - 视图扩展

extension View {
    /// 内容卡：实色白面 + 发丝描边 + 柔影（玻璃只给控件层）
    func glassCard(cornerRadius: CGFloat = OrbitRadius.card,
                   padding: CGFloat = OrbitSpace.lg) -> some View {
        self
            .padding(padding)
            .background {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(OrbitColor.surface1)
            }
            .overlay {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(OrbitColor.line, lineWidth: 1)
            }
            .shadow(color: Color(red: 0.13, green: 0.20, blue: 0.38).opacity(0.06),
                    radius: 12, y: 4)
    }

    /// 当前态卡：浅蓝面 + 主色描边（透镜落定态，不用黑边框）
    func currentCard(cornerRadius: CGFloat = OrbitRadius.card) -> some View {
        self
            .background {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(OrbitColor.primarySoft.opacity(0.55))
            }
            .overlay {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(OrbitColor.primary.opacity(0.55), lineWidth: 1.5)
            }
            .shadow(color: OrbitColor.primary.opacity(0.14), radius: 14, y: 5)
    }

    /// Blur Fade 错峰入场（Magic UI）：上移 + 模糊消退 + 弹簧落位
    func staggerIn(index: Int, appeared: Bool) -> some View {
        modifier(BlurFadeIn(index: index, appeared: appeared))
    }

    /// 横滑滚动边缘渐隐：两端内容熔进背景
    func horizontalEdgeFade() -> some View {
        mask {
            LinearGradient(
                stops: [
                    .init(color: .clear, location: 0),
                    .init(color: .black, location: 0.035),
                    .init(color: .black, location: 0.965),
                    .init(color: .clear, location: 1)
                ],
                startPoint: .leading, endPoint: .trailing)
        }
    }

    /// Sheet 生长感：detents + 拖动指示 + 大圆角，关闭快于打开由系统弹簧承担
    func haloSheet() -> some View {
        self
            .presentationDetents([.medium, .large])
            .presentationDragIndicator(.visible)
            .presentationCornerRadius(28)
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
                value: appeared)
    }
}

/// 加载骨架行：灰阶占位 + 微光扫过，reduced-motion 时静态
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

/// 顶栏玻璃：内容滚动后渐显毛玻璃 + 发丝线
struct GlassHeaderBackground: ViewModifier {
    let scrolled: Bool

    func body(content: Content) -> some View {
        content
            .background {
                Rectangle()
                    .fill(.ultraThinMaterial)
                    .opacity(scrolled ? 1 : 0)
                    .overlay(alignment: .bottom) {
                        Rectangle().fill(OrbitColor.line)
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
            .listRowInsets(EdgeInsets(top: 5, leading: OrbitSpace.lg,
                                      bottom: 5, trailing: OrbitSpace.lg))
    }
}
