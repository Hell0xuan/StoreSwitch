import Photos
import SwiftUI

private enum CleanerTab: Hashable, CaseIterable {
    case largeVideos
    case similarPhotos

    var title: String {
        switch self {
        case .largeVideos: return "大视频清理"
        case .similarPhotos: return "相似照片"
        }
    }
}

/// 相似照片 / 大视频清理大师：纯本地 Vision 相似度检测 + 系统「最近删除」保护。
struct PhotoCleanerView: View {
    @StateObject private var engine = PhotoCleanerEngine()
    @State private var activeTab: CleanerTab = .largeVideos
    @State private var selectedVideoIDs: Set<String> = []
    @State private var selectedPhotoIDs: Set<String> = []
    @State private var scrolled = false

    private var selectedVideos: [LargeVideoItem] {
        engine.largeVideos.filter { selectedVideoIDs.contains($0.id) }
    }

    private var selectedVideoBytes: Int64 {
        selectedVideos.reduce(0) { $0 + $1.fileSizeBytes }
    }

    var body: some View {
        VStack(spacing: 0) {
            VStack(spacing: OrbitSpace.sm) {
                PageHeader(eyebrow: "Halo / Cleaner", title: "相册瘦身") {
                    if let notice = engine.statusNotice {
                        StatusPill(
                            text: notice,
                            systemImage: "checkmark.circle.fill",
                            color: OrbitColor.success,
                            filled: true
                        )
                    } else if engine.hasPhotoPermission {
                        CircleActionButton(systemImage: "arrow.clockwise", prominent: false, label: "重新扫描") {
                            Task {
                                if activeTab == .largeVideos {
                                    await engine.scanLargeVideos()
                                } else {
                                    await engine.scanSimilarPhotos()
                                }
                            }
                        }
                    }
                }

                GlassTabs(options: CleanerTab.allCases, selection: $activeTab) { $0.title }
                    .padding(.horizontal, OrbitSpace.lg)
                    .padding(.bottom, OrbitSpace.md)
            }
            .glassHeader(scrolled: scrolled)

            if !engine.hasPhotoPermission {
                OrbitEmptyState(
                    eyebrow: "Photos Access / Halo",
                    headline: "需要相册访问权限",
                    message: "所有视频体积统计与相似照片识别均在本地离线完成，删除前会经系统确认并进入「最近删除」。"
                ) {
                    Button("去系统设置开启") {
                        if let url = URL(string: UIApplication.openSettingsURLString) {
                            UIApplication.shared.open(url)
                        }
                    }
                    .buttonStyle(OrbitButtonStyle(prominent: true))
                }
            } else {
                ScrollView {
                    Group {
                        switch activeTab {
                        case .largeVideos:
                            largeVideosSection
                        case .similarPhotos:
                            similarPhotosSection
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
        }
        .background { OrbitBackground() }
        .navigationBarTitleDisplayMode(.inline)
        .task {
            await engine.requestPermissionAndScanVideos()
        }
    }

    // MARK: - 大视频清理

    private var largeVideosSection: some View {
        VStack(alignment: .leading, spacing: OrbitSpace.lg) {
            let totalBytes = engine.largeVideos.reduce(Int64(0)) { $0 + $1.fileSizeBytes }

            ClayHeroCard {
                VStack(alignment: .leading, spacing: OrbitSpace.md) {
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            MicroLabel(text: "Top 50 Videos", color: OrbitColor.muted)
                            Text(ByteCountFormatter.string(fromByteCount: totalBytes, countStyle: .file))
                                .font(.system(size: 32, weight: .bold, design: .rounded))
                                .monospacedDigit()
                                .foregroundStyle(OrbitColor.primary)
                        }
                        Spacer()
                        if !selectedVideoIDs.isEmpty {
                            StatusPill(
                                text: "已选 \(selectedVideoIDs.count) 个",
                                systemImage: "checkmark.circle.fill",
                                color: OrbitColor.warning,
                                filled: true
                            )
                        }
                    }

                    if !selectedVideoIDs.isEmpty {
                        GlassActionButton(
                            title: "清理选中 · \(ByteCountFormatter.string(fromByteCount: selectedVideoBytes, countStyle: .file))",
                            systemImage: "trash.fill",
                            successTitle: "已清理",
                            isSuccess: false
                        ) {
                            let targets = selectedVideos.map(\.asset)
                            Task {
                                if await engine.deleteAssets(targets) {
                                    selectedVideoIDs.removeAll()
                                }
                            }
                        }
                    } else {
                        Text("按占用空间从大到小排列，勾选不需要的视频一键清理。")
                            .font(.system(size: 12.5))
                            .foregroundStyle(OrbitColor.muted)
                    }
                }
            }

            if engine.isScanningVideos {
                HStack(spacing: 10) {
                    ProgressView().tint(OrbitColor.primary)
                    Text("正在统计相册视频体积…")
                        .font(OrbitType.body)
                        .foregroundStyle(OrbitColor.muted)
                }
                .frame(maxWidth: .infinity)
                .glassCard()
            } else if engine.largeVideos.isEmpty {
                Text("相册里还没有占空间的视频。")
                    .font(OrbitType.body)
                    .foregroundStyle(OrbitColor.muted)
                    .frame(maxWidth: .infinity)
                    .glassCard()
            } else {
                SectionHeader(index: "01", title: "大体积视频", trailing: "\(engine.largeVideos.count)")

                LazyVStack(spacing: OrbitSpace.md) {
                    ForEach(engine.largeVideos) { item in
                        let checked = selectedVideoIDs.contains(item.id)
                        Button {
                            if checked {
                                selectedVideoIDs.remove(item.id)
                            } else {
                                selectedVideoIDs.insert(item.id)
                            }
                        } label: {
                            HStack(spacing: OrbitSpace.md) {
                                Group {
                                    if let thumb = item.thumbnail {
                                        Image(uiImage: thumb)
                                            .resizable()
                                            .scaledToFill()
                                    } else {
                                        Color.gray.opacity(0.2)
                                    }
                                }
                                .frame(width: 64, height: 64)
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

                                VStack(alignment: .leading, spacing: 4) {
                                    Text(item.formattedSize)
                                        .font(OrbitType.headline)
                                        .monospacedDigit()
                                        .foregroundStyle(OrbitColor.text)
                                    Text("\(item.formattedDuration) · \(item.resolutionText)")
                                        .font(.system(size: 12))
                                        .monospacedDigit()
                                        .foregroundStyle(OrbitColor.muted)
                                }
                                Spacer()
                                Image(systemName: checked ? "checkmark.circle.fill" : "circle")
                                    .font(.system(size: 22))
                                    .foregroundStyle(checked ? OrbitColor.primary : OrbitColor.line3)
                            }
                            .glassCard()
                            .overlay {
                                if checked {
                                    RoundedRectangle(cornerRadius: OrbitRadius.card, style: .continuous)
                                        .strokeBorder(OrbitColor.primary.opacity(0.6), lineWidth: 1.5)
                                }
                            }
                        }
                        .buttonStyle(OrbitCardButtonStyle())
                    }
                }
            }
        }
    }

    // MARK: - 相似照片清理

    private var similarPhotosSection: some View {
        VStack(alignment: .leading, spacing: OrbitSpace.lg) {
            ClayHeroCard {
                VStack(alignment: .leading, spacing: OrbitSpace.md) {
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            MicroLabel(text: "Vision Fingerprint", color: OrbitColor.primary)
                            Text(engine.similarGroups.isEmpty ? "连拍与相似照片识别" : "发现 \(engine.similarGroups.count) 组相似照片")
                                .font(.system(size: 20, weight: .bold))
                                .foregroundStyle(OrbitColor.text)
                        }
                        Spacer()
                        Button(engine.isScanningPhotos ? "扫描中…" : "开始扫描") {
                            Task {
                                await engine.scanSimilarPhotos()
                                autoSelectDuplicates()
                            }
                        }
                        .buttonStyle(OrbitButtonStyle(prominent: true))
                        .disabled(engine.isScanningPhotos)
                    }

                    if engine.isScanningPhotos {
                        ProgressView(value: engine.photoScanProgress)
                            .tint(OrbitColor.primary)
                        Text("正在本地比对最近 180 张照片的视觉特征…")
                            .font(.system(size: 12))
                            .foregroundStyle(OrbitColor.muted)
                    } else if !selectedPhotoIDs.isEmpty {
                        GlassActionButton(
                            title: "清理选中的 \(selectedPhotoIDs.count) 张相似照片",
                            systemImage: "trash.fill",
                            successTitle: "已移至最近删除",
                            isSuccess: false
                        ) {
                            let allAssets = engine.similarGroups.flatMap(\.assets)
                            let targets = allAssets.filter { selectedPhotoIDs.contains($0.localIdentifier) }
                            Task {
                                if await engine.deleteAssets(targets) {
                                    selectedPhotoIDs.removeAll()
                                }
                            }
                        }
                    } else {
                        Text("自动保留每组第一张，勾选其余高度相似照片即可批量安全移入最近删除。")
                            .font(.system(size: 12.5))
                            .foregroundStyle(OrbitColor.muted)
                    }
                }
            }

            if !engine.similarGroups.isEmpty {
                SectionHeader(index: "01", title: "相似照片分组", trailing: "\(engine.similarGroups.count) 组")

                LazyVStack(spacing: OrbitSpace.md) {
                    ForEach(Array(engine.similarGroups.enumerated()), id: \.element.id) { idx, group in
                        VStack(alignment: .leading, spacing: OrbitSpace.sm) {
                            Text("第 \(idx + 1) 组 · \(group.assets.count) 张")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(OrbitColor.text)

                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 10) {
                                    ForEach(Array(group.assets.enumerated()), id: \.element.localIdentifier) { pos, asset in
                                        let id = asset.localIdentifier
                                        let checked = selectedPhotoIDs.contains(id)
                                        Button {
                                            if checked {
                                                selectedPhotoIDs.remove(id)
                                            } else {
                                                selectedPhotoIDs.insert(id)
                                            }
                                        } label: {
                                            ZStack(alignment: .topTrailing) {
                                                Group {
                                                    if let img = group.thumbnails[id] {
                                                        Image(uiImage: img)
                                                            .resizable()
                                                            .scaledToFill()
                                                    } else {
                                                        Color.gray.opacity(0.2)
                                                    }
                                                }
                                                .frame(width: 98, height: 122)
                                                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                                                .overlay {
                                                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                                                        .strokeBorder(checked ? OrbitColor.primary : Color.clear, lineWidth: 2.5)
                                                }

                                                Image(systemName: checked ? "checkmark.circle.fill" : "circle")
                                                    .font(.system(size: 20))
                                                    .foregroundStyle(checked ? OrbitColor.primary : Color.white)
                                                    .shadow(radius: 3)
                                                    .padding(6)

                                                if pos == 0 {
                                                    VStack {
                                                        Spacer()
                                                        Text("建议保留")
                                                            .font(.system(size: 10, weight: .bold))
                                                            .foregroundStyle(.white)
                                                            .padding(.horizontal, 7)
                                                            .padding(.vertical, 3)
                                                            .background(Capsule().fill(Color.black.opacity(0.6)))
                                                            .padding(6)
                                                    }
                                                }
                                            }
                                        }
                                        .buttonStyle(OrbitCardButtonStyle())
                                    }
                                }
                            }
                        }
                        .glassCard()
                    }
                }
            }
        }
    }

    private func autoSelectDuplicates() {
        var next: Set<String> = []
        for group in engine.similarGroups {
            for asset in group.assets.dropFirst() {
                next.insert(asset.localIdentifier)
            }
        }
        selectedPhotoIDs = next
    }
}
