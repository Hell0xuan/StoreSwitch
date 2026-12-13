import ApplePackage
import SwiftUI

struct StoreView: View {
    @EnvironmentObject private var manager: StoreManager
    @State private var term = ""
    @State private var results: [Software] = []
    @State private var searching = false
    @State private var errorText: String?
    @State private var searchedTerm = ""

    var body: some View {
        NavigationStack {
            Group {
                if manager.currentAccount == nil {
                    ContentUnavailableView {
                        Label("还没有账号", systemImage: "person.crop.circle.badge.plus")
                    } description: {
                        Text("先到「账号」页添加一个地区小号，点一下账号卡即可切换商店地区。")
                    }
                } else if results.isEmpty && !searching {
                    ContentUnavailableView {
                        Label("搜索 \(manager.currentAccount?.regionDisplayName ?? "")商店", systemImage: "magnifyingglass")
                    } description: {
                        Text("输入 App 名称，点「获取」直接下载安装，全程不用退系统账号。")
                    }
                } else {
                    List(results) { software in
                        SoftwareRow(software: software)
                            .glassCard()
                            .orbitRow()
                    }
                    .listStyle(.plain)
                    .orbitListStyle()
                }
            }
            .background { OrbitBackground() }
            .navigationTitle("环轨商店")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) { accountMenu }
            }
            .searchable(text: $term, prompt: "搜索 App")
            .onSubmit(of: .search) { runSearch() }
            .overlay {
                if searching { ProgressView("搜索中…") }
            }
            .alert("出错了", isPresented: Binding(
                get: { errorText != nil },
                set: { if !$0 { errorText = nil } }
            )) {
                Button("好") { errorText = nil }
            } message: {
                Text(errorText ?? "")
            }
        }
    }

    /// 顶部地区切换菜单：点一下切换当前商店
    private var accountMenu: some View {
        Menu {
            ForEach(manager.accounts, id: \.email) { account in
                Button {
                    manager.switchTo(account)
                    if !searchedTerm.isEmpty { runSearch() }
                } label: {
                    Label("\(account.regionDisplayName) · \(account.email)",
                          systemImage: manager.currentAccount?.email == account.email
                              ? "checkmark.circle.fill" : "circle")
                }
            }
        } label: {
            HStack(spacing: 4) {
                Image(systemName: "globe")
                Text(manager.currentAccount?.regionDisplayName ?? "未选地区")
                    .font(.subheadline.weight(.medium))
                Image(systemName: "chevron.down").font(.caption2)
            }
        }
        .disabled(manager.accounts.isEmpty)
    }

    private func runSearch() {
        let query = term.trimmingCharacters(in: .whitespaces)
        guard !query.isEmpty else { return }
        searchedTerm = query
        searching = true
        errorText = nil
        Task {
            do {
                let found = try await manager.search(term: query)
                withAnimation(.spring(response: 0.45, dampingFraction: 0.85)) { results = found }
                if results.isEmpty {
                    errorText = "在\(manager.currentAccount?.regionDisplayName ?? "当前")商店没搜到「\(query)」"
                }
            } catch {
                errorText = manager.chineseMessage(for: error)
            }
            searching = false
        }
    }
}

struct SoftwareRow: View {
    @EnvironmentObject private var manager: StoreManager
    let software: Software

    private var downloadItem: DownloadItem? {
        manager.downloads.first { $0.software.id == software.id }
    }

    var body: some View {
        HStack(spacing: 12) {
            AsyncImage(url: URL(string: software.artworkUrl)) { image in
                image.resizable().scaledToFill()
            } placeholder: {
                RoundedRectangle(cornerRadius: 12).fill(.quaternary)
            }
            .frame(width: 56, height: 56)
            .clipShape(RoundedRectangle(cornerRadius: 12))

            VStack(alignment: .leading, spacing: 3) {
                Text(software.name).font(.headline).lineLimit(1)
                Text(software.primaryGenreName + " · " + software.artistName)
                    .font(.caption).foregroundStyle(.secondary).lineLimit(1)
                Text("v\(software.version) · \(sizeText) · iOS \(software.minimumOsVersion)+")
                    .font(.caption).foregroundStyle(.tertiary)
            }
            Spacer()
            actionButton
        }
        .padding(.vertical, 4)
    }

    private var sizeText: String {
        guard let bytes = software.fileSizeBytes.flatMap({ Int64($0) }) else { return "大小未知" }
        return ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
    }

    @ViewBuilder
    private var actionButton: some View {
        if let item = downloadItem {
            switch item.state {
            case .downloading(let fraction):
                VStack(spacing: 2) {
                    ProgressView(value: fraction).frame(width: 52)
                        .animation(.spring(response: 0.4, dampingFraction: 0.8), value: fraction)
                    Text("\(Int(fraction * 100))%").font(.caption2).foregroundStyle(.secondary)
                }
            case .preparing(let text), .installing(let text):
                VStack(spacing: 2) {
                    ProgressView()
                    Text(text).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                }
                .frame(width: 64)
            case .injecting:
                ProgressView()
            case .readyToInstall:
                Button("安装") { Task { await manager.install(itemID: item.id) } }
                    .buttonStyle(OrbitButtonStyle(prominent: true))
            case .failed:
                Button("重试") { manager.downloadAndInstall(software) }
                    .buttonStyle(OrbitButtonStyle())
            }
        } else {
            Button(priceText) { manager.downloadAndInstall(software) }
                .buttonStyle(OrbitButtonStyle(prominent: true))
        }
    }

    private var priceText: String {
        if (software.price ?? 0) == 0 { return "获取" }
        return software.formattedPrice ?? "付费"
    }
}
