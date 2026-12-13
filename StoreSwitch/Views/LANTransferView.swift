import PhotosUI
import SwiftUI
import UIKit
import UniformTypeIdentifiers

private struct PickedMediaTransfer: Transferable {
    let url: URL

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(importedContentType: .item) { received in
            let temp = FileManager.default.temporaryDirectory
                .appendingPathComponent("HaloPick_\(UUID().uuidString)_\(received.file.lastPathComponent)")
            try FileManager.default.copyItem(at: received.file, to: temp)
            return Self(url: temp)
        }
    }
}

/// Windows ↔ iPhone 局域网极速互传页面。
struct LANTransferView: View {
    @EnvironmentObject private var clipboard: ClipboardStore
    @StateObject private var engine = LANTransferEngine()
    @State private var showingFileImporter = false
    @State private var pickedMedia: [PhotosPickerItem] = []
    @State private var copiedAddress = false
    @State private var scrolled = false

    var body: some View {
        VStack(spacing: 0) {
            PageHeader(eyebrow: "Halo / AirBridge", title: "局域网快传") {
                HStack(spacing: OrbitSpace.sm) {
                    if let notice = engine.statusNotice {
                        StatusPill(
                            text: notice,
                            systemImage: "checkmark.circle.fill",
                            color: OrbitColor.success,
                            filled: true
                        )
                    }
                    Button(engine.isRunning ? "停止" : "启动") {
                        if engine.isRunning {
                            engine.stop()
                        } else {
                            engine.start()
                        }
                    }
                    .buttonStyle(OrbitButtonStyle(prominent: !engine.isRunning))
                }
            }
            .glassHeader(scrolled: scrolled)

            ScrollView {
                VStack(alignment: .leading, spacing: OrbitSpace.lg) {
                    heroConnectionCard

                    actionButtonsRow

                    if !engine.recentTexts.isEmpty {
                        receivedTextsSection
                    }

                    filesSection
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
        .fileImporter(
            isPresented: $showingFileImporter,
            allowedContentTypes: [.item],
            allowsMultipleSelection: true
        ) { result in
            if case let .success(urls) = result {
                for url in urls {
                    engine.importSecurityScopedFile(url)
                }
            }
        }
        .onChange(of: pickedMedia) { _, items in
            Task { await handlePickedMedia(items) }
        }
        .onAppear {
            engine.onReceiveText = { text in
                UIPasteboard.general.string = text
                clipboard.syncFromPasteboard(force: true)
            }
            engine.start()
        }
        .onDisappear {
            engine.stop()
        }
    }

    private var heroConnectionCard: some View {
        ClayHeroCard {
            VStack(alignment: .leading, spacing: OrbitSpace.md) {
                HStack(alignment: .center, spacing: OrbitSpace.md) {
                    VStack(alignment: .leading, spacing: 6) {
                        MicroLabel(text: "Local HTTP Bridge", color: OrbitColor.primary)
                        Text(engine.isRunning ? engine.serverURLString : "服务未启动")
                            .font(.system(size: 20, weight: .bold, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(OrbitColor.text)
                            .textSelection(.enabled)
                        Text("电脑与手机连接同一 Wi-Fi，在 Windows 浏览器打开上方地址即可极速互传文件（含 .ipa）与文本。")
                            .font(.system(size: 12.5))
                            .foregroundStyle(OrbitColor.muted)
                            .lineSpacing(3)
                    }

                    Spacer(minLength: 4)

                    if engine.isRunning, let qr = LANTransferEngine.makeQRCode(from: engine.serverURLString) {
                        Image(uiImage: qr)
                            .interpolation(.none)
                            .resizable()
                            .scaledToFit()
                            .frame(width: 84, height: 84)
                            .padding(6)
                            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.white))
                            .overlay {
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .strokeBorder(OrbitColor.line, lineWidth: 1)
                            }
                    }
                }

                if let error = engine.errorMessage {
                    StatusPill(
                        text: error,
                        systemImage: "exclamationmark.triangle.fill",
                        color: OrbitColor.danger
                    )
                }

                if engine.isRunning {
                    GlassActionButton(
                        title: "复制局域网访问地址",
                        systemImage: "doc.on.doc",
                        successTitle: "已复制地址",
                        isSuccess: copiedAddress
                    ) {
                        UIPasteboard.general.string = engine.serverURLString
                        withAnimation(OrbitMotion.morph) { copiedAddress = true }
                        DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) {
                            copiedAddress = false
                        }
                    }
                }
            }
        }
    }

    private var actionButtonsRow: some View {
        HStack(spacing: OrbitSpace.md) {
            Button {
                showingFileImporter = true
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "folder.badge.plus")
                        .font(.system(size: 14, weight: .bold))
                    Text("从文件添加")
                }
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(OrbitButtonStyle())

            PhotosPicker(
                selection: $pickedMedia,
                maxSelectionCount: 10,
                matching: .any(of: [.images, .videos])
            ) {
                HStack(spacing: 6) {
                    Image(systemName: "photo.on.rectangle")
                        .font(.system(size: 14, weight: .bold))
                    Text("从相册添加")
                }
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Color.white)
                .frame(maxWidth: .infinity)
                .frame(height: 42)
                .background(Capsule().fill(OrbitColor.primary))
                .shadow(color: OrbitColor.primary.opacity(0.26), radius: 10, y: 4)
            }
        }
    }

    private var receivedTextsSection: some View {
        VStack(alignment: .leading, spacing: OrbitSpace.sm) {
            SectionHeader(index: "01", title: "电脑发来的文本", trailing: "已同步剪贴板")
            ForEach(engine.recentTexts, id: \.self) { text in
                Button {
                    UIPasteboard.general.string = text
                    clipboard.syncFromPasteboard(force: true)
                } label: {
                    HStack {
                        Text(text)
                            .font(OrbitType.body)
                            .foregroundStyle(OrbitColor.text)
                            .lineLimit(2)
                            .multilineTextAlignment(.leading)
                        Spacer()
                        Image(systemName: "doc.on.doc")
                            .foregroundStyle(OrbitColor.primary)
                    }
                    .glassCard()
                }
                .buttonStyle(OrbitCardButtonStyle())
            }
        }
    }

    private var filesSection: some View {
        VStack(alignment: .leading, spacing: OrbitSpace.md) {
            HStack {
                SectionHeader(
                    index: engine.recentTexts.isEmpty ? "01" : "02",
                    title: "已传输 / 待共享文件",
                    trailing: "\(engine.files.count)"
                )
            }

            if engine.files.isEmpty {
                Text("还没有文件。从上方添加手机文件/照片给电脑下载，或在 Windows 浏览器直接拖入文件发给手机。")
                    .font(.system(size: 13))
                    .foregroundStyle(OrbitColor.muted)
                    .lineSpacing(3)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .glassCard()
            } else {
                LazyVStack(spacing: OrbitSpace.md) {
                    ForEach(engine.files) { item in
                        HStack(spacing: OrbitSpace.md) {
                            Image(systemName: iconName(for: item.name))
                                .font(.system(size: 18, weight: .semibold))
                                .foregroundStyle(OrbitColor.primary)
                                .frame(width: 40, height: 40)
                                .background(Circle().fill(OrbitColor.primarySoft))

                            VStack(alignment: .leading, spacing: 3) {
                                Text(item.name)
                                    .font(OrbitType.headline)
                                    .foregroundStyle(OrbitColor.text)
                                    .lineLimit(1)
                                Text(item.formattedSize)
                                    .font(.system(size: 12))
                                    .monospacedDigit()
                                    .foregroundStyle(OrbitColor.muted)
                            }
                            Spacer(minLength: 4)

                            ShareLink(item: item.url) {
                                Image(systemName: "square.and.arrow.up")
                                    .font(.system(size: 15, weight: .semibold))
                                    .foregroundStyle(OrbitColor.primary)
                                    .frame(width: 34, height: 34)
                                    .background(Circle().fill(OrbitColor.primarySoft))
                            }

                            Button {
                                withAnimation(OrbitMotion.exit) {
                                    engine.deleteFile(item)
                                }
                            } label: {
                                Image(systemName: "trash")
                                    .font(.system(size: 14, weight: .semibold))
                                    .foregroundStyle(OrbitColor.danger)
                                    .frame(width: 34, height: 34)
                                    .background(Circle().fill(OrbitColor.surface2))
                            }
                            .buttonStyle(OrbitCardButtonStyle())
                        }
                        .glassCard()
                    }
                }
            }
        }
    }

    private func handlePickedMedia(_ items: [PhotosPickerItem]) async {
        guard !items.isEmpty else { return }
        for item in items {
            if let file = try? await item.loadTransferable(type: PickedMediaTransfer.self) {
                engine.importCopiedFile(from: file.url, preferredName: file.url.lastPathComponent)
                try? FileManager.default.removeItem(at: file.url)
            } else if let data = try? await item.loadTransferable(type: Data.self) {
                let ext = item.supportedContentTypes.first?.preferredFilenameExtension ?? "jpg"
                engine.importData(data, preferredName: "Photo_\(Int(Date().timeIntervalSince1970)).\(ext)")
            }
        }
        pickedMedia.removeAll()
    }

    private func iconName(for filename: String) -> String {
        let lower = filename.lowercased()
        if lower.hasSuffix(".ipa") { return "app.gift.fill" }
        if lower.hasSuffix(".mov") || lower.hasSuffix(".mp4") { return "film.fill" }
        if lower.hasSuffix(".jpg") || lower.hasSuffix(".jpeg") || lower.hasSuffix(".png") || lower.hasSuffix(".heic") {
            return "photo.fill"
        }
        if lower.hasSuffix(".zip") || lower.hasSuffix(".7z") { return "doc.zipper" }
        return "doc.fill"
    }
}
