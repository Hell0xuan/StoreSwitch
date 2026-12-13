import SwiftUI

struct DownloadsView: View {
    @EnvironmentObject private var manager: StoreManager
    @State private var showingCertGuide = false

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Button {
                        showingCertGuide = true
                    } label: {
                        Label("首次安装前：安装并信任证书", systemImage: "checkmark.shield")
                    }
                } footer: {
                    Text("本机安装走本地 HTTPS，首次需信任一次证书，之后点「获取」直接装。")
                }

                Section("下载记录") {
                    if manager.downloads.isEmpty {
                        Text("暂无下载，去「商店」搜一个 App 点获取。")
                            .foregroundStyle(.secondary)
                    }
                    ForEach(manager.downloads) { item in
                        downloadRow(item)
                    }
                    .onDelete { offsets in
                        offsets.map { manager.downloads[$0] }
                            .forEach { manager.removeDownload($0) }
                    }
                }
            }
            .orbitListStyle()
            .navigationTitle("下载")
            .sheet(isPresented: $showingCertGuide) { CertificateGuideView() }
        }
    }

    private func downloadRow(_ item: DownloadItem) -> some View {
        HStack(spacing: 12) {
            AsyncImage(url: URL(string: item.software.artworkUrl)) { image in
                image.resizable().scaledToFill()
            } placeholder: {
                RoundedRectangle(cornerRadius: 10).fill(.quaternary)
            }
            .frame(width: 48, height: 48)
            .clipShape(RoundedRectangle(cornerRadius: 10))

            VStack(alignment: .leading, spacing: 3) {
                Text(item.software.name).font(.headline).lineLimit(1)
                Text(stateText(item.state))
                    .font(.caption)
                    .foregroundStyle(stateColor(item.state))
                    .lineLimit(2)
                if case .downloading(let fraction) = item.state {
                    ProgressView(value: fraction)
                        .animation(.spring(response: 0.4, dampingFraction: 0.8), value: fraction)
                }
            }
            Spacer()
            if case .readyToInstall = item.state {
                Button("安装") { Task { await manager.install(itemID: item.id) } }
                    .buttonStyle(OrbitButtonStyle(prominent: true))
            }
            if case .failed = item.state {
                Button("重试") { manager.downloadAndInstall(item.software) }
                    .buttonStyle(OrbitButtonStyle())
            }
        }
        .padding(.vertical, 2)
    }

    private func stateText(_ state: DownloadState) -> String {
        switch state {
        case .preparing(let text): return text + "…"
        case .downloading(let fraction): return "下载中 \(Int(fraction * 100))%"
        case .injecting: return "处理安装包…"
        case .readyToInstall: return "已下载，点安装到桌面"
        case .installing(let text): return text
        case .failed(let text): return "失败：" + text
        }
    }

    private func stateColor(_ state: DownloadState) -> Color {
        if case .failed = state { return .red }
        if case .readyToInstall = state { return .green }
        return .secondary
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
            List {
                Section("为什么要装证书") {
                    Text("环轨商店在本机起一个本地 HTTPS 服务把下载好的 App 交给系统安装。系统只信任带证书的本地服务，所以首次要安装并信任一次证书。证书只用于本机 localhost，不联网、不收集数据。")
                        .font(.subheadline)
                }
                Section("步骤") {
                    step(1, "点下面「下载证书」，Safari 打开后点「允许」下载描述文件")
                    step(2, "打开「设置」，顶部出现「已下载描述文件」，点进去安装")
                    step(3, "设置 → 通用 → 关于本机 → 证书信任设置，打开该 CA 的完全信任")
                    step(4, "回到环轨商店，点「获取」即可直接安装")
                }
                Section {
                    Button {
                        Task { await downloadCert() }
                    } label: {
                        HStack {
                            Label("下载证书", systemImage: "arrow.down.doc")
                            Spacer()
                            if working { ProgressView() }
                        }
                    }
                    .disabled(working)
                    if let errorText {
                        Text(errorText).font(.footnote).foregroundStyle(.red)
                    }
                }
            }
            .navigationTitle("证书引导")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { dismiss() }
                }
            }
        }
    }

    private func step(_ n: Int, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Text("\(n)")
                .font(.caption.weight(.bold))
                .frame(width: 20, height: 20)
                .background(Color.white.opacity(0.14), in: Circle())
                .foregroundStyle(.white)
            Text(text).font(.subheadline)
        }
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
