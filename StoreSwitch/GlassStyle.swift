import SwiftUI

/// 环轨商店 Orbit 视觉：黑白基调 + 液态玻璃 + 微交互。
/// 深黑背景、白色玻璃卡与描边，克制用色——强调色只用于当前账号、进度与成功状态。
/// 部署目标 iOS 26，使用原生 Liquid Glass（glassEffect）。

struct OrbitBackground: View {
    var body: some View {
        ZStack {
            Color.black
            // 微弱白色光晕，让玻璃透得出来
            Circle()
                .fill(Color.white.opacity(0.14))
                .frame(width: 360, height: 360)
                .blur(radius: 110)
                .offset(x: 150, y: -280)
            Circle()
                .fill(Color.white.opacity(0.08))
                .frame(width: 300, height: 300)
                .blur(radius: 110)
                .offset(x: -160, y: 280)
            // 轨道线
            Ellipse()
                .stroke(Color.white.opacity(0.10), lineWidth: 1)
                .frame(width: 560, height: 210)
                .rotationEffect(.degrees(-24))
                .offset(y: -190)
            Ellipse()
                .stroke(Color.white.opacity(0.06), lineWidth: 1)
                .frame(width: 640, height: 240)
                .rotationEffect(.degrees(18))
                .offset(y: 260)
        }
        .ignoresSafeArea()
    }
}

/// 按压弹性缩放的玻璃按钮（微交互）
struct OrbitButtonStyle: ButtonStyle {
    var prominent = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(prominent ? Color.black : Color.white)
            .padding(.horizontal, 16)
            .padding(.vertical, 7)
            .background {
                if prominent {
                    Capsule().fill(Color.white)
                }
            }
            .glassEffect(.regular.interactive(), in: Capsule())
            .overlay {
                Capsule().strokeBorder(Color.white.opacity(prominent ? 0.9 : 0.35), lineWidth: 1)
            }
            .scaleEffect(configuration.isPressed ? 0.92 : 1)
            .opacity(configuration.isPressed ? 0.85 : 1)
            .animation(.spring(response: 0.28, dampingFraction: 0.55), value: configuration.isPressed)
    }
}

extension View {
    /// 白色玻璃卡片：液态玻璃 + 高光描边 + 柔和阴影
    func glassCard(cornerRadius: CGFloat = 20) -> some View {
        self
            .padding(14)
            .glassEffect(.regular, in: RoundedRectangle(cornerRadius: cornerRadius))
            .overlay {
                RoundedRectangle(cornerRadius: cornerRadius)
                    .strokeBorder(
                        LinearGradient(
                            colors: [.white.opacity(0.45), .white.opacity(0.06)],
                            startPoint: .topLeading, endPoint: .bottomTrailing),
                        lineWidth: 1)
            }
            .shadow(color: .black.opacity(0.45), radius: 14, y: 6)
    }

    /// 列表套玻璃背景：隐藏系统底，透出黑底光晕
    func orbitListStyle() -> some View {
        self
            .scrollContentBackground(.hidden)
            .background { OrbitBackground() }
    }

    func orbitRow() -> some View {
        self
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
            .listRowInsets(EdgeInsets(top: 5, leading: 16, bottom: 5, trailing: 16))
    }
}
