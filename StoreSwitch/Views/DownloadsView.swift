import SwiftUI

struct DownloadsView: View {
    @EnvironmentObject private var manager: StoreManager
    @State private var showingCertGuide = false
    @State private var showingSubscriptions = false
    @State private var showingClipboard = false
    @State private var rowsAppeared = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                PageHeader(eyebrow: "Halo / Downloads", title: "下载")
                content
            }
            .background { OrbitBackground() }
            .toolbar(.hidden, for: .navigationBar)
            .sheet(isPresented: $showingCertGuide) { CertificateGuideView() }
            .sheet(isPresented: $showingSubscriptions) { SubscriptionsView() }
            .sheet(isPresented: $showingClipboard) { ClipboardView() }
            .onAppear {
                DispatchQueue.main.async {
                    withAnimation(OrbitMotion.enter) { rowsAppeared = true }
                }
            }
        }
    }

    @ViewBuilder
    private var content: some View {
        List {
            Section {
                Button {
                    showingCertGuide = true
                } label: {
                    HStack(spacing: 14) {
                        Image(systemName: "checkmark.shield")
                            .font(.system(size: 20, weight: .semibold))
                            .foregroundStyle(OrbitColor.highlight)
                            .frame(width: 44, height: 44)
                            .background(Circle().fill(OrbitColor.surface3))
                            .overlay { Circle().strokeBorder(OrbitColor.line3, lineWidth: 1) }
                        VStack(alignment: .leading, spacing: 3) {
                            Text("首次安装前：信任证书")
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundStyle(OrbitColor.text)
                            Text("本地 HTTPS 安装，只需一次")
                                .font(.system(size: 12))
                                .foregroundStyle(OrbitColor.muted)
                        }
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(OrbitColor.dim)
                    }
                    .glassCard()
                    .contentShape(Rectangle())
                }
                .buttonStyle(OrbitCardButtonStyle())
                .orbitRow()

                Button {
                    showingSubscriptions = true
                } label: {
                    HStack(spacing: 14) {
                        Image(systemName: "arrow.triangle.2.circlepath")
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundStyle(OrbitColor.highlight)
                            .frame(width: 44, height: 44)
                            .background(Circle().fill(OrbitColor.surface3))
                            .overlay { Circle().strokeBorder(OrbitColor.line3, lineWidth: 1) }
                        VStack(alignment: .leading, spacing: 3) {
                            Text("订阅提醒")
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundStyle(OrbitColor.text)
                            Text("小功能 · 续费前 3 天提醒")
                                .font(.system(size: 12))
                                .foregroundStyle(OrbitColor.muted)
                        }
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(OrbitColor.dim)
                    }
                    .glassCard()
                    .contentShape(Rectangle())
                }
                .buttonStyle(OrbitCardButtonStyle())
                .orbitRow()

                Button {
                    showingClipboard = true
                } label: {
                    HStack(spacing: 14) {
                        Image(systemName: "doc.on.clipboard")
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundStyle(OrbitColor.highlight)
                            .frame(width: 44, height: 44)
                            .background(Circle().fill(OrbitColor.surface3))
                            .overlay { Circle().strokeBorder(OrbitColor.line3, lineWidth: 1) }
                        VStack(alignment: .leading, spacing: 3) {
                            Text("剪贴板历史")
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundStyle(OrbitColor.text)
                            Text("小功能 · 复制过的内容都在这")
                                .font(.system(size: 12))
                                .foregroundStyle(OrbitColor.muted)
                        }
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(OrbitColor.dim)
                    }
                    .glassCard()
                    .contentShape(Rectangle())
                }
                .buttonStyle(OrbitCardButtonStyle())
                .orbitRow()
            }

            if manager.downloads.isEmpty {
                Section {
                    OrbitEmptyState(
                        eyebrow: "Nothing Here",
                        headline: "还没有下载",
                        message: "去「商店」搜一个 App，点「获取」就会出现在这里。")
                        .frame(height: 430)
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                }
            } else {
                Section {
                    ForEach(Array(manager.downloads.enumerated()), id: \.element.id) { index, item in
                        downloadRow(item)
                            .glassCard()
                            .staggerIn(index: index, appeared: rowsAppeared)
                            .orbitRow()
                    }
                    .onDelete { offsets in
                        offsets.map { manager.downloads[$0] }
                            .forEach { manager.removeDownload($0) }
                    }
                } header: {
                    MicroLabel(text: "History · \(manager.downloads.count)")
                        .padding(.bottom, 4)
                }
            }
        }
        .listStyle(.plain)
        .orbitListStyle()
    }

    private func downloadRow(_ item: DownloadItem) -> some View {
        HStack(spacing: 14) {
            AsyncImage(url: URL(string: item.software.artworkUrl)) { image in
                image.resizable().scaledToFill()
            } placeholder: {
                RoundedRectangle(cornerRadius: 13).fill(OrbitColor.surface3)
            }
            .frame(width: 54, height: 54)
            .clipShape(RoundedRectangle(cornerRadius: 13))
            .overlay {
                RoundedRectangle(cornerRadius: 13)
                    .strokeBorder(OrbitColor.line2, lineWidth: 1)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(item.software.name)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(OrbitColor.text)
                    .lineLimit(1)
                MicroLabel(text: stateLabel(item.state), color: stateColor(item.state))
                Text(stateText(item.state))
                    .font(.system(size: 12))
                    .monospacedDigit()
                    .foregroundStyle(OrbitColor.muted)
                    .lineLimit(2)
            }
            Spacer(minLength: 8)
            trailing(item)
        }
        .padding(.vertical, 2)
    }

    @ViewBuilder
    private func trailing(_ item: DownloadItem) -> some View {
        switch item.state {
        case .downloading(let fraction):
            CountRing(fraction: fraction)
        case .preparing, .injecting, .installing:
            ProgressView().tint(OrbitColor.highlight)
        case .readyToInstall:
            Button("安装") { Task { await manager.install(itemID: item.id) } }
                .buttonStyle(OrbitButtonStyle(prominent: true))
        case .failed:
            Button("重试") { manager.downloadAndInstall(item.software) }
                .buttonStyle(OrbitButtonStyle())
        }
    }

    private func stateLabel(_ state: DownloadState) -> String {
        switch state {
        case .preparing: return "Preparing"
        case .downloading: return "Downloading"
        case .injecting: return "Processing"
        case .readyToInstall: return "Ready"
        case .installing: return "Installing"
        case .failed: return "Failed"
        }
    }

    private func stateText(_ state: DownloadState) -> String {
        switch state {
        case .preparing(let text): return text + "…"
        case .downloading(let fraction): return "已下载 \(Int((fraction * 100).rounded()))%"
        case .injecting: return "处理安装包…"
        case .readyToInstall: return "已下载，点安装到桌面"
        case .installing(let text): return text
        case .failed(let text): return text
        }
    }

    /// 颜色只给状态：成功绿、失败红，其余灰阶
    private func stateColor(_ state: DownloadState) -> Color {
        if case .failed = state { return .red }
        if case .readyToInstall = state { return .green }
        return OrbitColor.muted
    }
}

/// 证书信任引导：本地 HTTPS 安装的前提，一次性操作。
struct CertificateGuideView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @State private var errorText: String?
    @State private var working = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                PageHeader(eyebrow: "Halo / Certificate", title: "证书引导")
                List {
                    Section {
                        Text("光环在本机起一个本地 HTTPS 服务把下载好的 App 交给系统安装。系统只信任带证书的本地服务，所以首次要安装并信任一次证书。证书只用于本机 localhost，不联网、不收集数据。")
                            .font(.system(size: 14))
                            .foregroundStyle(OrbitColor.muted)
                            .lineSpacing(5)
                            .glassCard()
                            .orbitRow()
                    }
                    Section {
                        step(1, "点下面「下载证书」，Safari 打开后点「允许」下载描述文件")
                        step(2, "打开「设置」，顶部出现「已下载描述文件」，点进去安装")
                        step(3, "设置 → 通用 → 关于本机 → 证书信任设置，打开该 CA 的完全信任")
                        step(4, "回到光环，点「获取」即可直接安装")
                    } header: {
                        MicroLabel(text: "Steps")
                            .padding(.bottom, 4)
                    }
                    Section {
                        Button {
                            Task { await downloadCert() }
                        } label: {
                            HStack(spacing: 10) {
                                Image(systemName: "arrow.down.doc")
                                Text("下载证书")
                                    .font(.system(size: 16, weight: .semibold))
                                Spacer()
                                if working { ProgressView().tint(OrbitColor.highlight) }
                            }
                            .foregroundStyle(OrbitColor.highlight)
                            .glassCard()
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(OrbitCardButtonStyle())
                        .disabled(working)
                        .orbitRow()
                        if let errorText {
                            Text(errorText).font(.footnote).foregroundStyle(.red)
                                .orbitRow()
                        }
                    }
                }
                .listStyle(.plain)
                .orbitListStyle()
            }
            .background { OrbitBackground() }
            .toolbar(.hidden, for: .navigationBar)
            .safeAreaInset(edge: .bottom) {
                Button("完成") { dismiss() }
                    .buttonStyle(OrbitButtonStyle(prominent: true))
                    .padding(.bottom, 12)
            }
        }
    }

    private func step(_ n: Int, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Text("\(n)")
                .font(.system(size: 12, weight: .bold))
                .monospacedDigit()
                .foregroundStyle(OrbitColor.background)
                .frame(width: 24, height: 24)
                .background(Circle().fill(OrbitColor.highlight))
            Text(text)
                .font(.system(size: 14))
                .foregroundStyle(OrbitColor.text)
                .lineSpacing(4)
            Spacer(minLength: 0)
        }
        .glassCard(padding: 14)
        .orbitRow()
    }

    private func downloadCert() async {
        working = true
        errorText = nil
        defer { working = false }
        do {
            let url = try await LocalInstaller.startCAServer()
            openURL(url)
        } catch {
            errorText = error.localizedDescription
        }
    }
}
