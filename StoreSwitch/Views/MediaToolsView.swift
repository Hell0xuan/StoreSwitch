import Photos
import PhotosUI
import SwiftUI
import UIKit

private enum MediaToolTab: Hashable, CaseIterable {
    case stitch
    case livePhoto

    var title: String {
        switch self {
        case .stitch: return "长截图拼接"
        case .livePhoto: return "Live Photo"
        }
    }
}

private struct StitchInputItem: Identifiable {
    let id = UUID()
    let image: UIImage
}

/// 长截图拼接 & Live Photo 工具箱。
struct MediaToolsView: View {
    @State private var activeTab: MediaToolTab = .stitch
    @State private var scrolled = false

    // 长截图拼接状态
    @State private var pickedItems: [PhotosPickerItem] = []
    @State private var inputs: [StitchInputItem] = []
    @State private var topCropPercent: Double = 4
    @State private var bottomCropPercent: Double = 3
    @State private var spacingPt: Double = 0
    @State private var stitchedImage: UIImage?
    @State private var isStitching = false
    @State private var stitchSaved = false

    // Live Photo 状态
    @State private var livePickerItem: PhotosPickerItem?
    @State private var liveVideoURL: URL?
    @State private var liveDuration: Double = 0
    @State private var frameTime: Double = 0
    @State private var framePreview: UIImage?
    @State private var isLoadingLive = false
    @State private var liveNotice: String?
    @State private var liveError: String?

    var body: some View {
        VStack(spacing: 0) {
            VStack(spacing: OrbitSpace.sm) {
                PageHeader(eyebrow: "Halo / Media Kit", title: "图片与实况") {
                    if activeTab == .stitch && !inputs.isEmpty {
                        CircleActionButton(systemImage: "trash", prominent: false, label: "清空图片") {
                            inputs.removeAll()
                            pickedItems.removeAll()
                            stitchedImage = nil
                        }
                    }
                }

                GlassTabs(options: MediaToolTab.allCases, selection: $activeTab) { $0.title }
                    .padding(.horizontal, OrbitSpace.lg)
                    .padding(.bottom, OrbitSpace.md)
            }
            .glassHeader(scrolled: scrolled)

            ScrollView {
                Group {
                    switch activeTab {
                    case .stitch:
                        stitchSection
                    case .livePhoto:
                        livePhotoSection
                    }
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
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: pickedItems) { _, newItems in
            Task { await loadPickedImages(newItems) }
        }
        .onChange(of: livePickerItem) { _, newItem in
            Task { await loadLivePhoto(newItem) }
        }
        .onDisappear {
            if let liveVideoURL {
                try? FileManager.default.removeItem(at: liveVideoURL)
            }
        }
    }

    // MARK: - 长截图拼接

    private var stitchSection: some View {
        VStack(alignment: .leading, spacing: OrbitSpace.lg) {
            ClayHeroCard {
                VStack(alignment: .leading, spacing: OrbitSpace.md) {
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            MicroLabel(text: "Vertical Stitch", color: OrbitColor.primary)
                            Text(inputs.isEmpty ? "多图竖向拼长图" : "已载入 \(inputs.count) 张截图")
                                .font(.system(size: 20, weight: .bold))
                                .foregroundStyle(OrbitColor.text)
                        }
                        Spacer()
                        PhotosPicker(
                            selection: $pickedItems,
                            maxSelectionCount: 12,
                            matching: .images
                        ) {
                            Label(inputs.isEmpty ? "选图" : "重选", systemImage: "photo.on.rectangle.angled")
                                .font(.system(size: 13.5, weight: .bold))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 14)
                                .frame(height: 36)
                                .background(Capsule().fill(OrbitColor.primary))
                        }
                    }
                    Text("自动按首图宽度对齐，支持裁掉衔接处状态栏与底部横条。")
                        .font(.system(size: 12.5))
                        .foregroundStyle(OrbitColor.muted)
                }
            }

            if !inputs.isEmpty {
                SectionHeader(index: "01", title: "拼接顺序", trailing: "可上下调整")

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: OrbitSpace.md) {
                        ForEach(Array(inputs.enumerated()), id: \.element.id) { index, item in
                            VStack(spacing: 8) {
                                Image(uiImage: item.image)
                                    .resizable()
                                    .scaledToFill()
                                    .frame(width: 96, height: 164)
                                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                                    .overlay(alignment: .topLeading) {
                                        Text("#\(index + 1)")
                                            .font(.system(size: 11, weight: .bold))
                                            .monospacedDigit()
                                            .foregroundStyle(.white)
                                            .padding(.horizontal, 7)
                                            .padding(.vertical, 3)
                                            .background(Capsule().fill(Color.black.opacity(0.55)))
                                            .padding(6)
                                    }

                                HStack(spacing: 6) {
                                    Button {
                                        moveInput(at: index, direction: -1)
                                    } label: {
                                        Image(systemName: "chevron.left")
                                            .font(.system(size: 11, weight: .bold))
                                            .frame(width: 26, height: 26)
                                            .background(Circle().fill(OrbitColor.surface2))
                                    }
                                    .disabled(index == 0)

                                    Button {
                                        inputs.remove(at: index)
                                        regenerateStitch()
                                    } label: {
                                        Image(systemName: "xmark")
                                            .font(.system(size: 11, weight: .bold))
                                            .foregroundStyle(OrbitColor.danger)
                                            .frame(width: 26, height: 26)
                                            .background(Circle().fill(OrbitColor.surface2))
                                    }

                                    Button {
                                        moveInput(at: index, direction: 1)
                                    } label: {
                                        Image(systemName: "chevron.right")
                                            .font(.system(size: 11, weight: .bold))
                                            .frame(width: 26, height: 26)
                                            .background(Circle().fill(OrbitColor.surface2))
                                    }
                                    .disabled(index == inputs.count - 1)
                                }
                            }
                            .glassCard(cornerRadius: 18, padding: 10)
                        }
                    }
                    .padding(.vertical, 4)
                }
                .horizontalEdgeFade()

                SectionHeader(index: "02", title: "衔接参数")

                VStack(spacing: OrbitSpace.md) {
                    sliderRow(title: "裁去次图顶部状态栏", value: $topCropPercent, range: 0...12, unit: "%")
                    sliderRow(title: "裁去前图底部横条", value: $bottomCropPercent, range: 0...12, unit: "%")
                    sliderRow(title: "图片间距", value: $spacingPt, range: 0...24, unit: "px")
                }
                .glassCard()
                .onChange(of: topCropPercent) { _, _ in regenerateStitch() }
                .onChange(of: bottomCropPercent) { _, _ in regenerateStitch() }
                .onChange(of: spacingPt) { _, _ in regenerateStitch() }

                if let stitchedImage {
                    SectionHeader(
                        index: "03",
                        title: "长图预览",
                        trailing: "\(Int(stitchedImage.size.width))×\(Int(stitchedImage.size.height))"
                    )

                    Image(uiImage: stitchedImage)
                        .resizable()
                        .scaledToFit()
                        .frame(maxWidth: .infinity)
                        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                        .glassCard(padding: 10)

                    GlassActionButton(
                        title: isStitching ? "正在生成…" : "保存长截图到相册",
                        systemImage: "square.and.arrow.down",
                        successTitle: "已保存到系统相册",
                        isSuccess: stitchSaved
                    ) {
                        Task {
                            try? await MediaToolsEngine.saveImageToPhotos(stitchedImage)
                            withAnimation(OrbitMotion.morph) { stitchSaved = true }
                            DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
                                stitchSaved = false
                            }
                        }
                    }
                }
            }
        }
    }

    private func sliderRow(title: String, value: Binding<Double>,
                           range: ClosedRange<Double>, unit: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(title)
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundStyle(OrbitColor.text)
                Spacer()
                Text("\(Int(value.wrappedValue))\(unit)")
                    .font(.system(size: 12.5, weight: .bold))
                    .monospacedDigit()
                    .foregroundStyle(OrbitColor.primary)
            }
            Slider(value: value, in: range, step: 1)
                .tint(OrbitColor.primary)
        }
    }

    private func moveInput(at index: Int, direction: Int) {
        let target = index + direction
        guard inputs.indices.contains(index), inputs.indices.contains(target) else { return }
        withAnimation(OrbitMotion.slide) {
            inputs.swapAt(index, target)
        }
        regenerateStitch()
    }

    private func loadPickedImages(_ items: [PhotosPickerItem]) async {
        guard !items.isEmpty else { return }
        var loaded: [StitchInputItem] = []
        for item in items {
            if let data = try? await item.loadTransferable(type: Data.self),
               let img = UIImage(data: data) {
                loaded.append(StitchInputItem(image: img))
            }
        }
        inputs = loaded
        regenerateStitch()
    }

    private func regenerateStitch() {
        let images = inputs.map(\.image)
        let top = CGFloat(topCropPercent / 100.0)
        let bottom = CGFloat(bottomCropPercent / 100.0)
        let gap = CGFloat(spacingPt)
        isStitching = true
        Task.detached(priority: .userInitiated) {
            let result = MediaToolsEngine.stitchImages(
                images,
                topCropRatio: top,
                bottomCropRatio: bottom,
                spacing: gap
            )
            await MainActor.run {
                stitchedImage = result
                isStitching = false
            }
        }
    }

    // MARK: - Live Photo 工具箱

    private var livePhotoSection: some View {
        VStack(alignment: .leading, spacing: OrbitSpace.lg) {
            ClayHeroCard {
                VStack(alignment: .leading, spacing: OrbitSpace.md) {
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            MicroLabel(text: "Live Photo Kit", color: OrbitColor.primary)
                            Text(liveVideoURL == nil ? "实况转视频 & 抽高清帧" : "已提取实况视频轨")
                                .font(.system(size: 20, weight: .bold))
                                .foregroundStyle(OrbitColor.text)
                        }
                        Spacer()
                        PhotosPicker(
                            selection: $livePickerItem,
                            matching: .livePhotos,
                            photoLibrary: .shared()
                        ) {
                            Label("选择实况", systemImage: "livephoto")
                                .font(.system(size: 13.5, weight: .bold))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 14)
                                .frame(height: 36)
                                .background(Capsule().fill(OrbitColor.primary))
                        }
                    }
                    Text("纯本地解析实况照片配对视频，无损导出短视频或逐帧提取高清照片。")
                        .font(.system(size: 12.5))
                        .foregroundStyle(OrbitColor.muted)
                }
            }

            if isLoadingLive {
                HStack(spacing: 10) {
                    ProgressView().tint(OrbitColor.primary)
                    Text("正在从相册读取实况轨道…")
                        .font(OrbitType.body)
                        .foregroundStyle(OrbitColor.muted)
                }
                .frame(maxWidth: .infinity)
                .glassCard()
            }

            if let liveError {
                StatusPill(
                    text: liveError,
                    systemImage: "exclamationmark.triangle.fill",
                    color: OrbitColor.danger
                )
            }

            if let liveNotice {
                StatusPill(
                    text: liveNotice,
                    systemImage: "checkmark.circle.fill",
                    color: OrbitColor.success,
                    filled: true
                )
            }

            if let liveVideoURL {
                SectionHeader(
                    index: "01",
                    title: "逐帧预览",
                    trailing: String(format: "%.2fs / %.2fs", frameTime, liveDuration)
                )

                if let framePreview {
                    Image(uiImage: framePreview)
                        .resizable()
                        .scaledToFit()
                        .frame(maxWidth: .infinity, maxHeight: 360)
                        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                        .glassCard(padding: 10)
                }

                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("拖动时间轴挑选最佳瞬间")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(OrbitColor.text)
                        Spacer()
                        Text(String(format: "%.2f 秒", frameTime))
                            .font(.system(size: 12.5, weight: .bold))
                            .monospacedDigit()
                            .foregroundStyle(OrbitColor.primary)
                    }
                    Slider(value: $frameTime, in: 0...max(0.1, liveDuration))
                        .tint(OrbitColor.primary)
                }
                .glassCard()
                .onChange(of: frameTime) { _, next in
                    Task {
                        framePreview = await MediaToolsEngine.extractFrame(from: liveVideoURL, at: next)
                    }
                }

                VStack(spacing: OrbitSpace.sm) {
                    Button {
                        Task {
                            do {
                                try await MediaToolsEngine.saveVideoToPhotos(liveVideoURL)
                                showLiveNotice("已将实况视频保存到相册")
                            } catch {
                                liveError = error.localizedDescription
                            }
                        }
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "film")
                            Text("保存为高清视频 (.mov)")
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(OrbitButtonStyle(prominent: true))

                    if let framePreview {
                        Button {
                            Task {
                                do {
                                    try await MediaToolsEngine.saveImageToPhotos(framePreview)
                                    showLiveNotice("已将当前帧原图保存到相册")
                                } catch {
                                    liveError = error.localizedDescription
                                }
                            }
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: "camera.viewfinder")
                                Text("保存当前帧原图")
                            }
                            .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(OrbitButtonStyle())
                    }
                }
            }
        }
    }

    private func loadLivePhoto(_ item: PhotosPickerItem?) async {
        guard let item else { return }
        liveError = nil
        liveNotice = nil
        isLoadingLive = true
        defer { isLoadingLive = false }

        if let prev = liveVideoURL {
            try? FileManager.default.removeItem(at: prev)
            liveVideoURL = nil
        }

        guard let assetID = item.itemIdentifier else {
            liveError = "未获取到照片标识，请确认已授予相册权限"
            return
        }

        do {
            let url = try await MediaToolsEngine.extractPairedVideoURL(from: assetID)
            let duration = await MediaToolsEngine.videoDuration(at: url)
            let initialTime = duration * 0.5
            let preview = await MediaToolsEngine.extractFrame(from: url, at: initialTime)
            liveVideoURL = url
            liveDuration = max(0.1, duration)
            frameTime = initialTime
            framePreview = preview
        } catch {
            liveError = error.localizedDescription
        }
    }

    private func showLiveNotice(_ message: String) {
        withAnimation(OrbitMotion.morph) { liveNotice = message }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.4) {
            withAnimation(OrbitMotion.exit) {
                if liveNotice == message { liveNotice = nil }
            }
        }
    }
}
