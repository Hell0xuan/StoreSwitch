import SwiftUI
import UIKit

/// 纯净前后双摄录像页：画中画可拖动小窗 + 上下分屏 + GPU 实时合成存相册。
struct DualCameraView: View {
    @StateObject private var engine = DualCameraEngine()
    @State private var dragStartOrigin: CGPoint?

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                PageHeader(eyebrow: "Halo / Dual Cam", title: "双摄") {
                    headerStatusPill
                }

                if !engine.isSupported {
                    OrbitEmptyState(
                        eyebrow: "Dual Cam / Halo",
                        headline: "当前设备不支持双摄",
                        message: "需要搭载 A12 及以上芯片的真机才能同时开启前后双路摄像头（模拟器不支持多摄）。"
                    )
                } else if engine.permissionDenied {
                    OrbitEmptyState(
                        eyebrow: "Permissions / Halo",
                        headline: "需要相机与麦克风权限",
                        message: "请在系统设置中允许 Halo 访问相机与麦克风，以便同时预览并录制前后双摄视频。"
                    ) {
                        Button {
                            if let url = URL(string: UIApplication.openSettingsURLString) {
                                UIApplication.shared.open(url)
                            }
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: "gearshape.fill")
                                Text("前往系统设置")
                            }
                        }
                        .buttonStyle(OrbitButtonStyle(prominent: true))
                    }
                } else {
                    viewfinderSection
                        .padding(.horizontal, OrbitSpace.lg)
                        .padding(.bottom, OrbitSpace.dockClearance)
                }
            }
            .background { OrbitBackground() }
            .toolbar(.hidden, for: .navigationBar)
            .onAppear { engine.start() }
            .onDisappear { engine.stop() }
        }
    }

    @ViewBuilder
    private var headerStatusPill: some View {
        if engine.isRecording {
            StatusPill(
                text: formattedDuration(engine.recordingSeconds),
                systemImage: "record.circle.fill",
                color: OrbitColor.danger,
                filled: true
            )
            .monospacedDigit()
        } else if let notice = engine.savedNotice {
            StatusPill(
                text: notice,
                systemImage: "checkmark.circle.fill",
                color: OrbitColor.success,
                filled: true
            )
        } else if engine.isRunning {
            StatusPill(
                text: engine.backIsPrimary ? "后摄主画面" : "前摄主画面",
                systemImage: "video.fill",
                color: OrbitColor.primary
            )
        } else {
            StatusPill(
                text: "准备中",
                systemImage: "camera.aperture",
                color: OrbitColor.muted
            )
        }
    }

    private var viewfinderSection: some View {
        VStack(spacing: OrbitSpace.md) {
            GeometryReader { geo in
                let size = geo.size
                ZStack(alignment: .top) {
                    Group {
                        switch engine.layoutMode {
                        case .pip:
                            pipViewfinder(in: size)
                        case .split:
                            splitViewfinder
                        }
                    }
                    .clipShape(RoundedRectangle(cornerRadius: OrbitRadius.hero, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: OrbitRadius.hero, style: .continuous)
                            .strokeBorder(
                                LinearGradient(
                                    colors: [Color.white.opacity(0.9), OrbitColor.line2.opacity(0.65)],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                lineWidth: 1.2
                            )
                    }
                    .shadow(color: Color(red: 0.08, green: 0.14, blue: 0.28).opacity(0.14), radius: 20, y: 8)

                    // 顶部悬浮模式切换条
                    HStack {
                        GlassTabs(
                            options: DualLayoutMode.allCases,
                            selection: $engine.layoutMode
                        ) { $0.title }
                        .frame(width: 156)

                        Spacer()

                        if let error = engine.errorMessage {
                            StatusPill(
                                text: error,
                                systemImage: "exclamationmark.triangle.fill",
                                color: OrbitColor.danger,
                                filled: true
                            )
                            .lineLimit(1)
                        }
                    }
                    .padding(14)

                    // 底部悬浮快门与镜头切换控制栏
                    VStack {
                        Spacer()
                        captureControls
                            .padding(.bottom, 16)
                    }
                }
            }
        }
    }

    private func pipViewfinder(in viewSize: CGSize) -> some View {
        let pipWidth: CGFloat = min(116, viewSize.width * 0.31)
        let pipHeight: CGFloat = pipWidth * (164.0 / 116.0)
        let margin: CGFloat = 14
        let topSafe: CGFloat = 64
        let bottomSafe: CGFloat = 104

        let maxX = max(margin, viewSize.width - pipWidth - margin)
        let maxY = max(topSafe, viewSize.height - pipHeight - bottomSafe)

        let curX = min(max(engine.pipNormalizedOrigin.x * viewSize.width, margin), maxX)
        let curY = min(max(engine.pipNormalizedOrigin.y * viewSize.height, topSafe), maxY)

        return ZStack(alignment: .topLeading) {
            MultiCamPreviewLayerView(
                engine: engine,
                port: engine.primaryPort,
                mirrored: engine.primaryIsMirrored
            )
            .frame(width: viewSize.width, height: viewSize.height)
            .background(Color.black)

            MultiCamPreviewLayerView(
                engine: engine,
                port: engine.secondaryPort,
                mirrored: engine.secondaryIsMirrored
            )
            .frame(width: pipWidth, height: pipHeight)
            .background(Color.black)
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.9), lineWidth: 1.5)
            }
            .shadow(color: .black.opacity(0.32), radius: 14, y: 6)
            .position(x: curX + pipWidth / 2, y: curY + pipHeight / 2)
            .gesture(
                DragGesture()
                    .onChanged { value in
                        let base = dragStartOrigin ?? CGPoint(x: curX, y: curY)
                        if dragStartOrigin == nil {
                            dragStartOrigin = base
                        }
                        let nextX = min(max(base.x + value.translation.width, margin), maxX)
                        let nextY = min(max(base.y + value.translation.height, topSafe), maxY)
                        engine.pipNormalizedOrigin = CGPoint(
                            x: viewSize.width > 0 ? nextX / viewSize.width : 0.64,
                            y: viewSize.height > 0 ? nextY / viewSize.height : 0.14
                        )
                    }
                    .onEnded { _ in
                        dragStartOrigin = nil
                    }
            )
            .onTapGesture {
                engine.swapCameras()
            }
        }
    }

    private var splitViewfinder: some View {
        VStack(spacing: 2) {
            MultiCamPreviewLayerView(
                engine: engine,
                port: engine.secondaryPort,
                mirrored: engine.secondaryIsMirrored
            )
            .background(Color.black)

            MultiCamPreviewLayerView(
                engine: engine,
                port: engine.primaryPort,
                mirrored: engine.primaryIsMirrored
            )
            .background(Color.black)
        }
    }

    private var captureControls: some View {
        HStack(spacing: 24) {
            Button {
                engine.swapCameras()
            } label: {
                Image(systemName: "arrow.triangle.2.circlepath.camera")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(Color.white)
                    .frame(width: 48, height: 48)
                    .background {
                        Circle()
                            .fill(.ultraThinMaterial)
                            .overlay(Circle().fill(Color.black.opacity(0.25)))
                    }
                    .overlay {
                        Circle().strokeBorder(Color.white.opacity(0.55), lineWidth: 1)
                    }
            }
            .buttonStyle(OrbitCardButtonStyle())
            .accessibilityLabel("切换主副镜头")

            Button {
                engine.toggleRecording()
            } label: {
                ZStack {
                    Circle()
                        .strokeBorder(Color.white.opacity(0.92), lineWidth: 3.5)
                        .frame(width: 72, height: 72)
                        .background(Circle().fill(.ultraThinMaterial.opacity(0.45)))

                    RoundedRectangle(
                        cornerRadius: engine.isRecording ? 8 : 28,
                        style: .continuous
                    )
                    .fill(OrbitColor.danger)
                    .frame(
                        width: engine.isRecording ? 28 : 56,
                        height: engine.isRecording ? 28 : 56
                    )
                }
            }
            .buttonStyle(OrbitCardButtonStyle())
            .disabled(!engine.isRunning)
            .opacity(engine.isRunning ? 1 : 0.5)
            .animation(OrbitMotion.morph, value: engine.isRecording)
            .accessibilityLabel(engine.isRecording ? "停止录像" : "开始双摄录像")

            Color.clear
                .frame(width: 48, height: 48)
                .accessibilityHidden(true)
        }
    }

    private func formattedDuration(_ totalSeconds: Int) -> String {
        let minutes = totalSeconds / 60
        let seconds = totalSeconds % 60
        return String(format: "%02d:%02d", minutes, seconds)
    }
}
