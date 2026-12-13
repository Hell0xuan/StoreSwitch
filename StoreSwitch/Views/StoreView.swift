import ApplePackage
import SwiftUI

struct StoreView: View {
    @EnvironmentObject private var manager: StoreManager
    @State private var term = ""
    @State private var results: [Software] = []
    @State private var searching = false
    @State private var errorText: String?
    @State private var searchedTerm = ""
    @State private var rowsAppeared = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                PageHeader(eyebrow: "Halo / Store", title: "光环商店") {
                    accountMenu
                }
                content
            }
            .background { OrbitBackground() }
            .toolbar(.hidden, for: .navigationBar)
            .searchable(text: $term, prompt: "搜索 App")
            .onSubmit(of: .search) { runSearch() }
            .overlay {
                if searching {
                    VStack(spacing: 12) {
                        ProgressView().tint(OrbitColor.highlight)
                        MicroLabel(text: "Searching")
                    }
                    .padding(22)
                    .glassCard(cornerRadius: 18, padding: 0)
                }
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

    @ViewBuilder
    private var content: some View {
        if manager.currentAccount == nil {
            OrbitEmptyState(
                eyebrow: "No Account Yet",
                headline: "先加一个地区小号",
                message: "到「账号」页登录一次，点一下账号卡就切换商店地区，全程不退系统主账号。")
        } else if results.isEmpty && !searching {
            OrbitEmptyState(
                eyebrow: "\(manager.currentAccount?.countryCode ?? "") Store",
                headline: "搜\(manager.currentAccount?.regionDisplayName ?? "")商店",
                message: "输入 App 名称，点「获取」直接下载安装到桌面。")
        } else {
            List {
                ForEach(Array(results.enumerated()), id: \.element.id) { index, software in
                    SoftwareRow(software: software)
                        .glassCard()
                        .staggerIn(index: index, appeared: rowsAppeared)
                        .orbitRow()
                }
            }
            .listStyle(.plain)
            .orbitListStyle()
        }
    }

    /// 顶部地区切换：玻璃胶囊，点一下切换当前商店
    private var accountMenu: some View {
        Menu {
            ForEach(manager.accounts, id: \.email) { account in
                Button {
                    withAnimation(OrbitMotion.slide) { manager.switchTo(account) }
                    if !searchedTerm.isEmpty { runSearch() }
                } label: {
                    Label("\(account.regionDisplayName) · \(account.email)",
                          systemImage: manager.currentAccount?.email == account.email
                              ? "checkmark.circle.fill" : "circle")
                }
            }
        } label: {
            HStack(spacing: 6) {
                Text(manager.currentAccount?.countryCode ?? "--")
                    .font(.system(size: 12, weight: .bold))
                    .monospacedDigit()
                Text(manager.currentAccount?.regionDisplayName ?? "未选地区")
                    .font(.system(size: 13, weight: .semibold))
                Image(systemName: "chevron.down")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(OrbitColor.muted)
            }
            .foregroundStyle(OrbitColor.highlight)
            .padding(.horizontal, 14)
            .padding(.vertical, 9)
            .glassEffect(.regular.interactive(), in: Capsule())
            .overlay { Capsule().strokeBorder(OrbitColor.line3, lineWidth: 1) }
        }
        .disabled(manager.accounts.isEmpty)
    }

    private func runSearch() {
        let query = term.trimmingCharacters(in: .whitespaces)
        guard !query.isEmpty else { return }
        searchedTerm = query
        searching = true
        errorText = nil
        rowsAppeared = false
        Task {
            do {
                let found = try await manager.search(term: query)
                results = found
                // 下一帧再触发，错峰入场才看得见
                DispatchQueue.main.async {
                    withAnimation(OrbitMotion.enter) { rowsAppeared = true }
                }
                if found.isEmpty {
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
        HStack(spacing: 14) {
            AsyncImage(url: URL(string: software.artworkUrl)) { image in
                image.resizable().scaledToFill()
            } placeholder: {
                RoundedRectangle(cornerRadius: 14).fill(OrbitColor.surface3)
            }
            .frame(width: 60, height: 60)
            .clipShape(RoundedRectangle(cornerRadius: 14))
            .overlay {
                RoundedRectangle(cornerRadius: 14)
                    .strokeBorder(OrbitColor.line2, lineWidth: 1)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(software.name)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(OrbitColor.text)
                    .lineLimit(1)
                Text(software.primaryGenreName + " · " + software.artistName)
                    .font(.system(size: 12))
                    .foregroundStyle(OrbitColor.muted)
                    .lineLimit(1)
                Text("v\(software.version) · \(sizeText) · iOS \(software.minimumOsVersion)+")
                    .font(.system(size: 12))
                    .monospacedDigit()
                    .foregroundStyle(OrbitColor.dim)
                    .lineLimit(1)
            }
            Spacer(minLength: 8)
            actionButton
        }
        .padding(.vertical, 2)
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
                CountRing(fraction: fraction)
            case .preparing(let text), .installing(let text):
                VStack(spacing: 5) {
                    ProgressView().tint(OrbitColor.highlight)
                    Text(text)
                        .font(.system(size: 11))
                        .foregroundStyle(OrbitColor.muted)
                        .lineLimit(1)
                }
                .frame(width: 66)
            case .injecting:
                VStack(spacing: 5) {
                    ProgressView().tint(OrbitColor.highlight)
                    Text("处理中")
                        .font(.system(size: 11))
                        .foregroundStyle(OrbitColor.muted)
                }
                .frame(width: 66)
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
