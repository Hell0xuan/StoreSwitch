import ApplePackage
import SwiftUI
import UIKit

struct StoreView: View {
    @EnvironmentObject private var manager: StoreManager
    @State private var term = ""
    @State private var results: [Software] = []
    @State private var searching = false
    @State private var errorText: String?
    @State private var searchedTerm = ""
    @State private var rowsAppeared = false
    @State private var showingLogin = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                PageHeader(eyebrow: "Halo / Store", title: "光环商店")
                accountStrip
                searchBar
                content
            }
            .background { OrbitBackground() }
            .toolbar(.hidden, for: .navigationBar)
            .sheet(isPresented: $showingLogin) { LoginView() }
            .overlay {
                if searching {
                    VStack(spacing: 12) {
                        ProgressView().tint(OrbitColor.highlight)
                        Text("搜索中").font(.system(size: 12, weight: .semibold)).foregroundStyle(OrbitColor.muted)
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

    private var searchBar: some View {
        HStack(spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(OrbitColor.dim)
                TextField("搜索 App", text: $term)
                    .font(.system(size: 16))
                    .submitLabel(.search)
                    .onSubmit { runSearch() }
                    .autocorrectionDisabled()
                if !term.isEmpty {
                    Button { term = "" } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(OrbitColor.dim)
                    }
                }
            }
            .padding(.horizontal, 14)
            .frame(height: 46)
            .background(Capsule().fill(OrbitColor.surface3))
            .overlay { Capsule().strokeBorder(OrbitColor.line3, lineWidth: 1) }

            Button { runSearch() } label: {
                Text("搜索")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(OrbitColor.background)
                    .padding(.horizontal, 18)
                    .frame(height: 46)
                    .background(Capsule().fill(OrbitColor.highlight))
            }
            .buttonStyle(OrbitCardButtonStyle())
            .disabled(term.trimmingCharacters(in: .whitespaces).isEmpty || searching)
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 10)
    }

    /// 单列表：搜索结果在上，下载区在下（下载不再单独成页）
    private var content: some View {
        List {
            if manager.currentAccount == nil {
                Section {
                    OrbitEmptyState(
                        eyebrow: "No Account Yet",
                        headline: "先加一个地区小号",
                        message: "添加地区小号后，点账号卡就切换商店地区，全程不退系统主账号。") {
                        Button("添加账号") { showingLogin = true }
                            .buttonStyle(OrbitButtonStyle(prominent: true))
                    }
                    .orbitRow()
                }
            } else if results.isEmpty && !searching {
                Section {
                    Text("在\(manager.currentAccount?.regionDisplayName ?? "")商店搜索，输入 App 名称点「获取」直接下载安装到桌面。")
                        .font(.system(size: 13))
                        .foregroundStyle(OrbitColor.muted)
                        .glassCard()
                        .orbitRow()
                }
            } else {
                Section {
                    ForEach(Array(results.enumerated()), id: \.element.id) { index, software in
                        SoftwareRow(software: software)
                            .glassCard()
                            .staggerIn(index: index, appeared: rowsAppeared)
                            .orbitRow()
                    }
                } header: {
                    Text("搜索结果 · \(results.count)")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(OrbitColor.muted)
                        .padding(.bottom, 2)
                }
            }

            DownloadsSection()
        }
        .listStyle(.plain)
        .orbitListStyle()
    }

    /// 账号横滑行：点卡切换商店地区，卡上小按钮切系统账号，末尾 + 添加
    private var accountStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                ForEach(manager.accounts, id: \.email) { account in
                    accountCard(account)
                }
                Button { showingLogin = true } label: {
                    VStack(spacing: 6) {
                        Image(systemName: "plus")
                            .font(.system(size: 16, weight: .bold))
                        Text("添加账号")
                            .font(.system(size: 12, weight: .semibold))
                    }
                    .foregroundStyle(OrbitColor.muted)
                    .frame(width: 104, height: 116)
                    .background(RoundedRectangle(cornerRadius: 14).fill(OrbitColor.surface2))
                    .overlay {
                        RoundedRectangle(cornerRadius: 14)
                            .strokeBorder(OrbitColor.line3,
                                          style: StrokeStyle(lineWidth: 1, dash: [5, 4]))
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(OrbitCardButtonStyle())
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 2)
        }
        .padding(.bottom, 10)
    }

    private func accountCard(_ account: Account) -> some View {
        let isCurrent = manager.currentAccount?.email == account.email
        return VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Text(account.countryCode)
                    .font(.system(size: 12, weight: .bold))
                    .monospacedDigit()
                    .foregroundStyle(isCurrent ? OrbitColor.background : OrbitColor.highlight)
                    .frame(width: 40, height: 40)
                    .background(Circle().fill(isCurrent ? OrbitColor.highlight : OrbitColor.surface3))
                VStack(alignment: .leading, spacing: 1) {
                    Text("\(account.regionDisplayName)商店")
                        .font(.system(size: 17, weight: .bold))
                        .foregroundStyle(OrbitColor.text)
                        .lineLimit(1)
                    Text(account.email)
                        .font(.system(size: 12))
                        .foregroundStyle(OrbitColor.muted)
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
                if isCurrent {
                    Text("当前账号")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(OrbitColor.background)
                        .padding(.horizontal, 9).padding(.vertical, 4)
                        .background(Capsule().fill(OrbitColor.highlight))
                }
            }
            HStack(spacing: 8) {
                Button {
                    withAnimation(OrbitMotion.slide) { manager.switchTo(account) }
                    if !searchedTerm.isEmpty { runSearch() }
                } label: {
                    Text(isCurrent ? "正在使用" : "切换商店")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(isCurrent ? OrbitColor.muted : OrbitColor.background)
                        .frame(maxWidth: .infinity)
                        .frame(height: 34)
                        .background(Capsule().fill(isCurrent ? OrbitColor.surface3 : OrbitColor.highlight))
                }
                .buttonStyle(OrbitCardButtonStyle())
                .disabled(isCurrent)

                Button {
                    // 系统账号切换只能在苹果界面完成：复制邮箱并直达账号页
                    UIPasteboard.general.string = account.email
                    if let url = URL(string: "itms-ui://") {
                        UIApplication.shared.open(url)
                    }
                } label: {
                    Text("切系统账号")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(OrbitColor.highlight)
                        .frame(maxWidth: .infinity)
                        .frame(height: 34)
                        .background(Capsule().fill(OrbitColor.surface3))
                        .overlay { Capsule().strokeBorder(OrbitColor.line3, lineWidth: 1) }
                }
                .buttonStyle(OrbitCardButtonStyle())
            }
        }
        .padding(12)
        .frame(width: 232, height: 116, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 16).fill(OrbitColor.surface1))
        .overlay {
            RoundedRectangle(cornerRadius: 16)
                .strokeBorder(isCurrent ? OrbitColor.highlight : OrbitColor.line,
                              lineWidth: isCurrent ? 2 : 1)
        }
        .shadow(color: .black.opacity(isCurrent ? 0.12 : 0.05),
                radius: isCurrent ? 10 : 6, y: 3)
        .contentShape(Rectangle())
        .onTapGesture {
            withAnimation(OrbitMotion.slide) { manager.switchTo(account) }
            if !searchedTerm.isEmpty { runSearch() }
        }
        .contextMenu {
            Button {
                UIPasteboard.general.string = account.email
                if let url = URL(string: "itms-ui://") {
                    UIApplication.shared.open(url)
                }
            } label: {
                Label("切系统 App Store 账号", systemImage: "person.crop.circle.badge.checkmark")
            }
            Button(role: .destructive) { manager.deleteAccount(account) } label: {
                Label("删除账号", systemImage: "trash")
            }
        }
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
        HStack(spacing: 12) {
            AsyncImage(url: URL(string: software.artworkUrl)) { image in
                image.resizable().scaledToFill()
            } placeholder: {
                RoundedRectangle(cornerRadius: 13).fill(OrbitColor.surface3)
            }
            .frame(width: 56, height: 56)
            .clipShape(RoundedRectangle(cornerRadius: 13))
            .overlay {
                RoundedRectangle(cornerRadius: 13)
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
