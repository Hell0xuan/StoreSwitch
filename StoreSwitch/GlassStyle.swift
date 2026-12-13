import SwiftUI

/// 光环 Halo 设计系统 v1.1
/// DawnUI 黑白令牌 + 弹簧微交互 × Clay 大字版式/主视觉/留白 × iOS 26 液态玻璃。
/// 全灰阶，颜色只给成功/失败/临近到期状态；强调靠黑白反转。

enum OrbitColor {
    static let background = Color(red: 0xF5 / 255, green: 0xF5 / 255, blue: 0xF7 / 255)   // #F5F5F7
    static let surface1 = Color(red: 0xFF / 255, green: 0xFF / 255, blue: 0xFF / 255)     // #FFFFFF
    static let surface2 = Color(red: 0xFB / 255, green: 0xFB / 255, blue: 0xFD / 255)     // #FBFBFD
    static let surface3 = Color(red: 0xED / 255, green: 0xED / 255, blue: 0xF0 / 255)     // #EDEDF0
    static let line = Color(red: 0xE7 / 255, green: 0xE7 / 255, blue: 0xE7 / 255)         // #E7E7E7
    static let line2 = Color(red: 0xD9 / 255, green: 0xD9 / 255, blue: 0xD9 / 255)        // #D9D9D9
    static let line3 = Color(red: 0xC7 / 255, green: 0xC7 / 255, blue: 0xCC / 255)        // #C7C7CC
    static let text = Color(red: 0x1D / 255, green: 0x1D / 255, blue: 0x1F / 255)         // #1D1D1F
    static let highlight = Color(red: 0x11 / 255, green: 0x11 / 255, blue: 0x13 / 255)    // #111113
    static let muted = Color(red: 0x6E / 255, green: 0x6E / 255, blue: 0x73 / 255)        // #6E6E73
    static let dim = Color(red: 0xAE / 255, green: 0xAE / 255, blue: 0xB2 / 255)          // #AEAEB2
}

enum OrbitMotion {
    /// DawnUI 按压弹簧：缩小、松开过冲回弹
    static let press = Animation.spring(response: 0.28, dampingFraction: 0.55)
    /// DawnUI 切换弹簧：胶囊滑动不跳变
    static let slide = Animation.spring(response: 0.42, dampingFraction: 0.78)
    /// 入场弹簧
    static let enter = Animation.spring(response: 0.45, dampingFraction: 0.82)
}

struct OrbitBackground: View {
    var body: some View {
        ZStack {
            OrbitColor.background
            // 极淡顶部光，让玻璃导航层透得出来，不干扰内容
            Circle()
                .fill(Color.white.opacity(0.7))
                .frame(width: 320, height: 320)
                .blur(radius: 110)
                .offset(y: -300)
        }
        .ignoresSafeArea()
    }
}

/// uppercase 微标签：宽字距、小字、灰色（DawnUI）
struct MicroLabel: View {
    let text: String
    var color: Color = OrbitColor.muted

    var body: some View {
        Text(text.uppercased())
            .font(.system(size: 10, weight: .semibold))
            .tracking(1.2)
            .foregroundStyle(color)
    }
}

/// 紧凑顶栏：20pt 标题 + 右侧动作，工具型 App 版式
struct PageHeader<Trailing: View>: View {
    let eyebrow: String
    let title: String
    @ViewBuilder var trailing: () -> Trailing

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            Text(title)
                .font(.system(size: 20, weight: .bold))
                .tracking(-0.4)
                .foregroundStyle(OrbitColor.highlight)
                .lineLimit(1)
            Spacer(minLength: 8)
            trailing()
        }
        .padding(.horizontal, 16)
        .padding(.top, 10)
        .padding(.bottom, 10)
    }
}

extension PageHeader where Trailing == EmptyView {
    init(eyebrow: String, title: String) {
        self.init(eyebrow: eyebrow, title: title) { EmptyView() }
    }
}

/// Clay 主视觉：液态玻璃光环——厚环体左上高光、右下渐暗，留缺口+卫星点，
/// 一形三义：轨道 / 订阅周期 / 玻璃光晕。与 App 图标同一语言，纯 SwiftUI 绘制。
struct OrbitHero: View {
    var size: CGFloat = 72
    @State private var appeared = false

    private var ringGradient: AngularGradient {
        AngularGradient(
            colors: [Color(white: 0.08), Color(white: 0.35), Color(white: 0.62),
                     Color(white: 0.78), Color(white: 0.45), Color(white: 0.08)],
            center: .center,
            startAngle: .degrees(-135),
            endAngle: .degrees(225))
    }

    var body: some View {
        ZStack {
            // 光晕
            Circle()
                .fill(Color(white:0.75).opacity(0.35))
                .frame(width: size * 1.3, height: size * 1.3)
                .blur(radius: 44)
            // 内侧柔光
            Circle()
                .stroke(Color(white:0.70).opacity(0.35), lineWidth: size * 0.10)
                .frame(width: size * 0.72, height: size * 0.72)
                .blur(radius: 18)
            // 光环主体：厚环 + 缺口（订阅周期未闭合处）
            Circle()
                .trim(from: 0.045, to: 0.965)
                .stroke(ringGradient,
                        style: StrokeStyle(lineWidth: size * 0.20, lineCap: .round))
                .frame(width: size, height: size)
                .rotationEffect(.degrees(-38))
                .shadow(color: .black.opacity(0.18), radius: 24, y: 14)
            // 环面高光弧（液态玻璃反光）
            Circle()
                .trim(from: 0.58, to: 0.86)
                .stroke(Color.white.opacity(0.85),
                        style: StrokeStyle(lineWidth: size * 0.045, lineCap: .round))
                .frame(width: size * 1.10, height: size * 1.10)
                .rotationEffect(.degrees(-38))
                .blur(radius: 1.2)
            // 卫星点落在缺口旁：轨道上的订阅节点
            Circle()
                .fill(OrbitColor.highlight)
                .frame(width: 13, height: 13)
                .shadow(color: .black.opacity(0.25), radius: 8)
                .offset(x: size * 0.50, y: -size * 0.34)
            Circle()
                .fill(OrbitColor.muted)
                .frame(width: 6, height: 6)
                .offset(x: -size * 0.58, y: size * 0.30)
        }
        .frame(width: size * 1.55, height: size * 1.40)
        .scaleEffect(appeared ? 1 : 0.88)
        .opacity(appeared ? 1 : 0)
        .onAppear { withAnimation(OrbitMotion.enter) { appeared = true } }
        .accessibilityHidden(true)
    }
}

/// 简洁空状态：小光环 + 一句话 + 可选按钮，靠上排布不占满屏
struct OrbitEmptyState<Action: View>: View {
    let eyebrow: String
    let headline: String
    let message: String
    @ViewBuilder var action: () -> Action

    var body: some View {
        VStack(spacing: 0) {
            OrbitHero()
            Text(headline)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(OrbitColor.highlight)
                .multilineTextAlignment(.center)
                .padding(.top, 14)
            Text(message)
                .font(.system(size: 13))
                .foregroundStyle(OrbitColor.muted)
                .multilineTextAlignment(.center)
                .lineSpacing(3)
                .padding(.top, 6)
                .padding(.horizontal, 32)
            action()
                .padding(.top, 16)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 36)
        .padding(.bottom, 24)
    }
}

extension OrbitEmptyState where Action == EmptyView {
    init(eyebrow: String, headline: String, message: String) {
        self.init(eyebrow: eyebrow, headline: headline, message: message) { EmptyView() }
    }
}

/// DawnUI 计数环：环形进度 + 中心等宽百分比，数字滚动
struct CountRing: View {
    let fraction: Double
    var size: CGFloat = 54
    var lineWidth: CGFloat = 4

    private var clamped: Double { min(max(fraction, 0), 1) }

    var body: some View {
        ZStack {
            Circle()
                .stroke(OrbitColor.line2, lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: clamped)
                .stroke(OrbitColor.highlight,
                        style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Text("\(Int((clamped * 100).rounded()))")
                .font(.system(size: size * 0.30, weight: .bold))
                .monospacedDigit()
                .foregroundStyle(OrbitColor.highlight)
                .contentTransition(.numericText(value: clamped * 100))
            Text("%")
                .font(.system(size: size * 0.16, weight: .semibold))
                .foregroundStyle(OrbitColor.muted)
                .offset(x: size * 0.30, y: size * 0.20)
        }
        .frame(width: size, height: size)
        .animation(OrbitMotion.slide, value: clamped)
        .accessibilityLabel("下载进度 \(Int((clamped * 100).rounded()))%")
    }
}

/// 按压弹性缩放的玻璃按钮（DawnUI 微交互）
struct OrbitButtonStyle: ButtonStyle {
    var prominent = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 14, weight: .semibold))
            .monospacedDigit()
            .foregroundStyle(prominent ? OrbitColor.background : OrbitColor.highlight)
            .padding(.horizontal, 17)
            .padding(.vertical, 8)
            .background {
                if prominent {
                    Capsule().fill(OrbitColor.highlight)
                }
            }
            .glassEffect(.regular.interactive(), in: Capsule())
            .overlay {
                Capsule().strokeBorder(
                    prominent ? OrbitColor.highlight : OrbitColor.line3,
                    lineWidth: 1)
            }
            .scaleEffect(configuration.isPressed ? 0.92 : 1)
            .opacity(configuration.isPressed ? 0.85 : 1)
            .animation(OrbitMotion.press, value: configuration.isPressed)
    }
}

/// 整卡按压反馈（账号卡/订阅卡）
struct OrbitCardButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.975 : 1)
            .opacity(configuration.isPressed ? 0.9 : 1)
            .animation(OrbitMotion.press, value: configuration.isPressed)
    }
}

extension View {
    /// 紧凑实色卡：白底 + 1px 发丝描边 + 轻阴影（玻璃只给导航层）
    func glassCard(cornerRadius: CGFloat = 14, padding: CGFloat = 12) -> some View {
        self
            .padding(padding)
            .background {
                RoundedRectangle(cornerRadius: cornerRadius)
                    .fill(OrbitColor.surface1)
            }
            .overlay {
                RoundedRectangle(cornerRadius: cornerRadius)
                    .strokeBorder(OrbitColor.line, lineWidth: 1)
            }
            .shadow(color: .black.opacity(0.05), radius: 6, y: 2)
    }

    /// 错峰入场：index 越大延迟越多（上限封顶），spring 上浮淡入
    func staggerIn(index: Int, appeared: Bool) -> some View {
        self
            .opacity(appeared ? 1 : 0)
            .offset(y: appeared ? 0 : 10)
            .animation(OrbitMotion.enter.delay(Double(min(index, 10)) * 0.045),
                       value: appeared)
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
            .listRowInsets(EdgeInsets(top: 4, leading: 16, bottom: 4, trailing: 16))
    }
}
