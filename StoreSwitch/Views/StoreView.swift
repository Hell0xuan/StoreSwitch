import ApplePackage
import SwiftUI
import UIKit

/// 商店页（工作站主模块）：账号横滑卡 + 搜索 + 逛（精选/货架/热门榜）+ 最近打开。
/// 点「获取」走系统 App Store 原生下载：打开产品页，由系统完成下载安装。
struct StoreView: View {
    @EnvironmentObject private var manager: StoreManager
    @State private var term = ""
    @State private var results: [Software] = []
    @State private var searching = false
    @State private var errorText: String?
    @State private var searchedTerm = ""
    @State private var rowsAppeared = false
    @State private var showingLogin = false
    @State private var scrolled = false

    // 逛：榜单与货架
    @State private var chartKind: ChartKind = .free
    @State private var genre: Genre = .all
    @State private var chartItems: [ChartApp] = []
    @State private var shelves: [(Genre, [ChartApp])] = []
    @State private var chartLoading = false
    @State private var chartError: String?
    @State private var chartCountry = ""
    @State private var recent: [RecentApp] = RecentApp.load()

    private var isBrowsing: Bool { searchedTerm.isEmpty && !searching }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                VStack(spacing: 0) {
                    PageHeader(eyebrow: "Halo / Workstation", title: "商店")
                    accountStrip
                    searchBar
                }
                .glassHeader(scrolled: scrolled)
                content
            }
            .background { OrbitBackground() }
            .toolbar(.hidden, for: .navigationBar)
            .sheet(isPresented: $showingLogin) { LoginView().haloSheet() }
            .overlay {
                if searching {
                    VStack(spacing: 12) {
                        ProgressView().tint(OrbitColor.primary)
                        Text("正在搜索…")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(OrbitColor.muted)
                    }
                    .padding(22)
                    .glassCard(cornerRadius: OrbitRadius.hero, padding: 0)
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
            .task { await loadBrowseIfNeeded() }
            .onChange(of: manager.currentAccount?.email) { _, _ in
                Task { await loadBrowseIfNeeded(force: true) }
            }
            .onChange(of: term) { _, newValue in
                if newValue.trimmingCharacters(in: .whitespaces).isEmpty {
                    withAnimation(OrbitMotion.exit) {
                        searchedTerm = ""
                        results = []
                    }
                }
            }
        }
    }

    // MARK: 搜索栏（48 一行一高度）

    private var searchBar: some View {
        HStack(spacing: OrbitSpace.sm) {
            HaloSearchField(placeholder: "搜索 App", text: $term) { runSearch() }
            Button { runSearch() } label: {
                Text("搜索")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(Color.white)
                    .padding(.horizontal, 20)
                    .frame(height: 48)
                    .background(Capsule().fill(OrbitColor.primary))
                    .shadow(color: OrbitColor.primary.opacity(0.28), radius: 10, y: 4)
            }
            .buttonStyle(OrbitCardButtonStyle())
            .disabled(searching)
            .opacity(term.trimmingCharacters(in: .whitespaces).isEmpty ? 0.45 : 1)
        }
        .padding(.horizontal, OrbitSpace.lg)
        .padding(.bottom, OrbitSpace.md)
    }

    // MARK: 内容：搜索结果 / 逛 / 最近打开

    private var content: some View {
        List {
            if manager.currentAccount == nil {
                Section {
                    OrbitEmptyState(
                        eyebrow: "No Account Yet",
                        headline: "先加一个地区小号",
                        message: "添加后点账号卡切换商店地区，再逛该地区的热门榜。") {
                        Button("添加账号") { showingLogin = true }
                            .buttonStyle(OrbitButtonStyle(prominent: true))
                    }
                    .orbitRow()
                }
            } else if !isBrowsing {
                Section {
                    ForEach(Array(results.enumerated()), id: \.element.id) { index, software in
                        SoftwareRow(software: software) { openNative(software) }
                            .glassCard()
                            .staggerIn(index: index, appeared: rowsAppeared)
                            .orbitRow()
                    }
                } header: {
                    SectionHeader(index: "02", title: "搜索结果",
                                  trailing: "\(results.count) 个")
                }
            } else {
                browseSections
            }

            if !recent.isEmpty {
                Section {
                    ForEach(recent) { item in
                        recentRow(item)
                            .glassCard(padding: 12)
                            .orbitRow()
                    }
                } header: {
                    SectionHeader(index: "04", title: "最近打开",
                                  trailing: "\(recent.count) 个")
                }
            }
        }
        .listStyle(.plain)
        .orbitListStyle()
        .contentMargins(.bottom, 96, for: .scrollContent)
        .onScrollGeometryChange(for: Bool.self) { geometry in
            geometry.contentOffset.y > 24
        } action: { _, newValue in
            scrolled = newValue
        }
        .animation(OrbitMotion.slide, value: chartKind)
        .animation(OrbitMotion.slide, value: genre)
        .refreshable { await loadBrowseIfNeeded(force: true) }
    }

    // MARK: 逛：精选大卡 + 榜单切换 + 热门榜 + 分类货架

    @ViewBuilder
    private var browseSections: some View {
        if chartLoading && chartItems.isEmpty {
            Section {
                ForEach(0..<6, id: \.self) { _ in
                    SkeletonRow()
                        .glassCard(padding: 0)
                        .orbitRow()
                }
            } header: {
                SectionHeader(index: "01",
                              title: "正在加载\(manager.currentAccount?.regionDisplayName ?? "")热门榜")
            }
        } else if let chartError, chartItems.isEmpty {
            Section {
                VStack(spacing: OrbitSpace.md) {
                    Image(systemName: "wifi.exclamationmark")
                        .font(.system(size: 28))
                        .foregroundStyle(OrbitColor.warning)
                    Text(chartError)
                        .font(.system(size: 13))
                        .foregroundStyle(OrbitColor.muted)
                        .multilineTextAlignment(.center)
                    Button("重新加载") {
                        Task { await loadBrowseIfNeeded(force: true) }
                    }
                    .buttonStyle(OrbitButtonStyle(prominent: true))
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, OrbitSpace.xl)
                .orbitRow()
            }
        } else {
            // 精选：榜单前 5 大卡横滑
            if !chartItems.isEmpty {
                Section {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: OrbitSpace.md) {
                            ForEach(Array(chartItems.prefix(5).enumerated()),
                                    id: \.element.id) { index, app in
                                featuredCard(app, rank: index + 1)
                            }
                        }
                        .padding(.horizontal, 2)
                        .padding(.vertical, 4)
                        .scrollTargetLayout()
                    }
                    .scrollTargetBehavior(.viewAligned)
                    .horizontalEdgeFade()
                    .orbitRow()
                } header: {
                    SectionHeader(index: "01",
                                  title: "\(manager.currentAccount?.regionDisplayName ?? "")精选",
                                  trailing: chartKind.label)
                }
            }

            // 榜单/分类切换 chips（透镜选中）
            Section {
                VStack(alignment: .leading, spacing: OrbitSpace.sm) {
                    chipRow(ChartKind.allCases, selection: chartKind) { kind in
                        withAnimation(OrbitMotion.slide) { chartKind = kind }
                        Task { await loadChart() }
                    }
                    chipRow(Genre.allCases, selection: genre) { item in
                        withAnimation(OrbitMotion.slide) { genre = item }
                        Task { await loadChart() }
                    }
                }
                .orbitRow()
            }

            // 热门榜竖排带名次
            Section {
                ForEach(Array(chartItems.enumerated()), id: \.element.id) { index, app in
                    chartRow(app, rank: index + 1)
                        .glassCard(padding: 12)
                        .staggerIn(index: index, appeared: rowsAppeared)
                        .orbitRow()
                }
            } header: {
                SectionHeader(index: "02",
                              title: "\(genre.label)\(chartKind.label)",
                              trailing: "\(chartItems.count) 个")
            }

            // 分类货架：每类一排横滑
            ForEach(Array(shelves.enumerated()), id: \.offset) { _, shelf in
                let shelfGenre = shelf.0
                let apps = shelf.1
                Section {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: OrbitSpace.md) {
                            ForEach(apps) { app in
                                shelfCard(app)
                            }
                        }
                        .padding(.horizontal, 2)
                        .padding(.vertical, 4)
                        .scrollTargetLayout()
                    }
                    .scrollTargetBehavior(.viewAligned)
                    .horizontalEdgeFade()
                    .orbitRow()
                } header: {
                    SectionHeader(index: "03", title: "\(shelfGenre.label)货架",
                                  trailing: "\(apps.count) 个")
                }
            }
        }
    }

    private func chipRow<T: Hashable & Identifiable>(
        _ items: [T], selection: T, onPick: @escaping (T) -> Void
    ) -> some View where T: ChipLabel {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: OrbitSpace.sm) {
                ForEach(items) { item in
                    let selected = item == selection
                    Button { onPick(item) } label: {
                        Text(item.label)
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(selected ? Color.white : OrbitColor.primary)
                            .padding(.horizontal, 16)
                            .frame(height: 40)
                            .background(Capsule().fill(
                                selected ? OrbitColor.primary : OrbitColor.primarySoft))
                            .overlay {
                                Capsule().strokeBorder(OrbitColor.line2, lineWidth: 1)
                            }
                    }
                    .buttonStyle(OrbitCardButtonStyle())
                }
            }
            .padding(.vertical, 2)
        }
        .horizontalEdgeFade()
    }

    private func featuredCard(_ app: ChartApp, rank: Int) -> some View {
        VStack(alignment: .leading, spacing: OrbitSpace.sm) {
            HStack(alignment: .top) {
                AsyncImage(url: URL(string: app.iconURL)) { image in
                    image.resizable().scaledToFill()
                } placeholder: {
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .fill(OrbitColor.primarySoft)
                }
                .frame(width: 84, height: 84)
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .strokeBorder(OrbitColor.line2, lineWidth: 1)
                }
                Spacer()
                Text("\(rank)")
                    .font(.system(size: 34, weight: .bold))
                    .monospacedDigit()
                    .foregroundStyle(OrbitColor.primary.opacity(0.35))
            }
            Text(app.name)
                .font(OrbitType.headline)
                .foregroundStyle(OrbitColor.text)
                .lineLimit(2)
            Text(app.category)
                .font(OrbitType.caption)
                .foregroundStyle(OrbitColor.muted)
                .lineLimit(1)
            Button(app.priceText) { openNative(app) }
                .buttonStyle(OrbitButtonStyle(prominent: true))
        }
        .padding(OrbitSpace.lg)
        .frame(width: 216, alignment: .leading)
        .background {
            RoundedRectangle(cornerRadius: OrbitRadius.hero, style: .continuous)
                .fill(OrbitColor.surface1)
        }
        .overlay {
            RoundedRectangle(cornerRadius: OrbitRadius.hero, style: .continuous)
                .strokeBorder(OrbitColor.line, lineWidth: 1)
        }
        .shadow(color: OrbitColor.primary.opacity(0.10), radius: 16, y: 6)
    }

    private func chartRow(_ app: ChartApp, rank: Int) -> some View {
        HStack(spacing: OrbitSpace.md) {
            Text("\(rank)")
                .font(.system(size: rank <= 3 ? 22 : 17, weight: .bold))
                .monospacedDigit()
                .foregroundStyle(rank <= 3 ? OrbitColor.primary : OrbitColor.dim)
                .frame(width: 34)
            AsyncImage(url: URL(string: app.iconURL)) { image in
                image.resizable().scaledToFill()
            } placeholder: {
                RoundedRectangle(cornerRadius: 13, style: .continuous)
                    .fill(OrbitColor.primarySoft)
            }
            .frame(width: 56, height: 56)
            .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 13, style: .continuous)
                    .strokeBorder(OrbitColor.line2, lineWidth: 1)
            }
            VStack(alignment: .leading, spacing: OrbitSpace.xs) {
                Text(app.name)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(OrbitColor.text)
                    .lineLimit(1)
                Text(app.category)
                    .font(OrbitType.caption)
                    .foregroundStyle(OrbitColor.muted)
                    .lineLimit(1)
            }
            Spacer(minLength: OrbitSpace.sm)
            Button(app.priceText) { openNative(app) }
                .buttonStyle(OrbitButtonStyle(prominent: true))
        }
    }

    private func shelfCard(_ app: ChartApp) -> some View {
        VStack(alignment: .leading, spacing: OrbitSpace.sm) {
            AsyncImage(url: URL(string: app.iconURL)) { image in
                image.resizable().scaledToFill()
            } placeholder: {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(OrbitColor.primarySoft)
            }
            .frame(width: 72, height: 72)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(OrbitColor.line2, lineWidth: 1)
            }
            Text(app.name)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(OrbitColor.text)
                .lineLimit(2)
                .frame(width: 96, alignment: .leading)
            Button(app.priceText) { openNative(app) }
                .buttonStyle(OrbitButtonStyle())
        }
        .padding(OrbitSpace.md)
        .frame(width: 128, alignment: .leading)
        .background {
            RoundedRectangle(cornerRadius: OrbitRadius.card, style: .continuous)
                .fill(OrbitColor.surface1)
        }
        .overlay {
            RoundedRectangle(cornerRadius: OrbitRadius.card, style: .continuous)
                .strokeBorder(OrbitColor.line, lineWidth: 1)
        }
        .shadow(color: Color(red: 0.13, green: 0.20, blue: 0.38).opacity(0.06),
                radius: 12, y: 4)
    }

    private func recentRow(_ item: RecentApp) -> some View {
        HStack(spacing: OrbitSpace.md) {
            AsyncImage(url: URL(string: item.iconURL)) { image in
                image.resizable().scaledToFill()
            } placeholder: {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(OrbitColor.primarySoft)
            }
            .frame(width: 48, height: 48)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            VStack(alignment: .leading, spacing: OrbitSpace.xs) {
                Text(item.name)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(OrbitColor.text)
                    .lineLimit(1)
                Text(item.date.formatted(date: .abbreviated, time: .shortened))
                    .font(OrbitType.caption)
                    .foregroundStyle(OrbitColor.dim)
            }
            Spacer(minLength: OrbitSpace.sm)
            Button("打开") { openNative(id: item.id, name: item.name, iconURL: item.iconURL) }
                .buttonStyle(OrbitButtonStyle())
        }
    }

    // MARK: 原生下载：打开 App Store 产品页

    private func openNative(_ app: ChartApp) {
        openNative(id: app.id, name: app.name, iconURL: app.iconURL)
    }

    private func openNative(_ software: Software) {
        openNative(id: String(software.id), name: software.name,
                   iconURL: software.artworkUrl)
    }

    private func openNative(id: String, name: String, iconURL: String) {
        recent.removeAll { $0.id == id }
        recent.insert(RecentApp(id: id, name: name, iconURL: iconURL, date: Date()), at: 0)
        recent = Array(recent.prefix(10))
        RecentApp.save(recent)
        if let url = URL(string: "itms-apps://itunes.apple.com/app/id\(id)") {
            UIApplication.shared.open(url)
        }
    }

    // MARK: 榜单取数（Apple 公开 RSS，视图层）

    private func loadBrowseIfNeeded(force: Bool = false) async {
        guard let account = manager.currentAccount else { return }
        let country = account.countryCode.lowercased()
        guard force || country != chartCountry || chartItems.isEmpty else { return }
        chartCountry = country
        await loadChart()
        await loadShelves(country: country)
    }

    private func loadChart() async {
        guard let account = manager.currentAccount else { return }
        let country = account.countryCode.lowercased()
        chartLoading = true
        chartError = nil
        rowsAppeared = false
        do {
            chartItems = try await ChartService.fetch(
                country: country, kind: chartKind, genre: genre, limit: 50)
            DispatchQueue.main.async {
                withAnimation(OrbitMotion.enter) { rowsAppeared = true }
            }
        } catch {
            chartError = "热门榜加载失败，检查网络后下拉重试。"
        }
        chartLoading = false
    }

    private func loadShelves(country: String) async {
        var loaded: [(Genre, [ChartApp])] = []
        for shelfGenre in [Genre.games, .social, .tools, .entertainment] {
            if let apps = try? await ChartService.fetch(
                country: country, kind: .free, genre: shelfGenre, limit: 10),
               !apps.isEmpty {
                loaded.append((shelfGenre, apps))
            }
        }
        shelves = loaded
    }

    // MARK: 账号横滑卡

    private var accountStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: OrbitSpace.md) {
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
                    .foregroundStyle(OrbitColor.primary)
                    .frame(width: 104, height: 132)
                    .background(RoundedRectangle(cornerRadius: OrbitRadius.card, style: .continuous)
                        .fill(OrbitColor.surface1))
                    .overlay {
                        RoundedRectangle(cornerRadius: OrbitRadius.card, style: .continuous)
                            .strokeBorder(OrbitColor.primary.opacity(0.45),
                                          style: StrokeStyle(lineWidth: 1, dash: [5, 4]))
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(OrbitCardButtonStyle())
            }
            .padding(.horizontal, OrbitSpace.lg)
            .padding(.vertical, 2)
            .scrollTargetLayout()
        }
        .scrollTargetBehavior(.viewAligned)
        .horizontalEdgeFade()
        .padding(.bottom, OrbitSpace.md)
    }

    private func accountCard(_ account: Account) -> some View {
        let isCurrent = manager.currentAccount?.email == account.email
        return VStack(alignment: .leading, spacing: OrbitSpace.sm) {
            HStack(spacing: OrbitSpace.sm) {
                Text(account.countryCode)
                    .font(.system(size: 12, weight: .bold))
                    .monospacedDigit()
                    .foregroundStyle(isCurrent ? Color.white : OrbitColor.primary)
                    .frame(width: 40, height: 40)
                    .background(Circle().fill(
                        isCurrent ? OrbitColor.primary : OrbitColor.primarySoft))
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(account.regionDisplayName)商店")
                        .font(OrbitType.headline)
                        .foregroundStyle(OrbitColor.text)
                        .lineLimit(1)
                    Text(account.email)
                        .font(OrbitType.caption)
                        .foregroundStyle(OrbitColor.muted)
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
                if isCurrent {
                    StatusPill(text: "当前", systemImage: "checkmark",
                               color: OrbitColor.primary, filled: true)
                }
            }
            HStack(spacing: OrbitSpace.sm) {
                // 主动作：切系统账号（原生下载配套）
                Button {
                    UIPasteboard.general.string = account.email
                    if let url = URL(string: "itms-apps://apps.apple.com/account") {
                        UIApplication.shared.open(url)
                    }
                } label: {
                    Text("切系统账号")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(Color.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 40)
                        .background(Capsule().fill(OrbitColor.primary))
                }
                .buttonStyle(OrbitCardButtonStyle())

                Button {
                    withAnimation(OrbitMotion.slide) { manager.switchTo(account) }
                    if !searchedTerm.isEmpty { runSearch() }
                } label: {
                    Text(isCurrent ? "正在逛" : "逛此地区")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(OrbitColor.primary)
                        .frame(maxWidth: .infinity)
                        .frame(height: 40)
                        .background(Capsule().fill(OrbitColor.surface1))
                        .overlay { Capsule().strokeBorder(OrbitColor.line2, lineWidth: 1) }
                }
                .buttonStyle(OrbitCardButtonStyle())
                .disabled(isCurrent)
            }
        }
        .padding(OrbitSpace.lg)
        .frame(width: 248, height: 132, alignment: .leading)
        .modifier(AccountCardSurface(isCurrent: isCurrent))
        .contentShape(Rectangle())
        .onTapGesture {
            withAnimation(OrbitMotion.slide) { manager.switchTo(account) }
            if !searchedTerm.isEmpty { runSearch() }
        }
        .contextMenu {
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
        let country = (manager.currentAccount?.countryCode ?? "US").lowercased()
        Task {
            do {
                // 公开搜索接口，按当前地区，不依赖登录会话
                var comps = URLComponents(string: "https://itunes.apple.com/search")!
                comps.queryItems = [
                    URLQueryItem(name: "term", value: query),
                    URLQueryItem(name: "country", value: country),
                    URLQueryItem(name: "media", value: "software"),
                    URLQueryItem(name: "limit", value: "30")
                ]
                let (data, _) = try await URLSession.shared.data(from: comps.url!)
                struct SearchResponse: Decodable { let results: [Software] }
                let found = try JSONDecoder().decode(SearchResponse.self, from: data).results
                results = found
                DispatchQueue.main.async {
                    withAnimation(OrbitMotion.enter) { rowsAppeared = true }
                }
                if found.isEmpty {
                    errorText = "在\(manager.currentAccount?.regionDisplayName ?? "当前")商店没搜到「\(query)」"
                }
            } catch {
                errorText = "搜索失败，检查网络后重试"
            }
            searching = false
        }
    }
}

private struct AccountCardSurface: ViewModifier {
    let isCurrent: Bool
    func body(content: Content) -> some View {
        if isCurrent {
            content.currentCard()
        } else {
            content
                .background {
                    RoundedRectangle(cornerRadius: OrbitRadius.card, style: .continuous)
                        .fill(OrbitColor.surface1)
                }
                .overlay {
                    RoundedRectangle(cornerRadius: OrbitRadius.card, style: .continuous)
                        .strokeBorder(OrbitColor.line, lineWidth: 1)
                }
                .shadow(color: Color(red: 0.13, green: 0.20, blue: 0.38).opacity(0.06),
                        radius: 12, y: 4)
        }
    }
}

// MARK: - 搜索结果行（获取 = 原生下载）

struct SoftwareRow: View {
    let software: Software
    var onGet: () -> Void = {}

    var body: some View {
        HStack(spacing: OrbitSpace.md) {
            AsyncImage(url: URL(string: software.artworkUrl)) { image in
                image.resizable().scaledToFill()
            } placeholder: {
                RoundedRectangle(cornerRadius: 13, style: .continuous)
                    .fill(OrbitColor.primarySoft)
            }
            .frame(width: 56, height: 56)
            .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 13, style: .continuous)
                    .strokeBorder(OrbitColor.line2, lineWidth: 1)
            }
            VStack(alignment: .leading, spacing: OrbitSpace.xs) {
                Text(software.name)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(OrbitColor.text)
                    .lineLimit(1)
                Text(software.primaryGenreName + " · " + software.artistName)
                    .font(OrbitType.caption)
                    .foregroundStyle(OrbitColor.muted)
                    .lineLimit(1)
                Text("v\(software.version) · \(sizeText) · iOS \(software.minimumOsVersion)+")
                    .font(OrbitType.caption)
                    .monospacedDigit()
                    .foregroundStyle(OrbitColor.dim)
                    .lineLimit(1)
            }
            Spacer(minLength: OrbitSpace.sm)
            Button(priceText) { onGet() }
                .buttonStyle(OrbitButtonStyle(prominent: true))
        }
        .padding(.vertical, 2)
    }

    private var sizeText: String {
        guard let bytes = software.fileSizeBytes.flatMap({ Int64($0) }) else { return "大小未知" }
        return ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
    }

    private var priceText: String {
        if (software.price ?? 0) == 0 { return "获取" }
        return software.formattedPrice ?? "付费"
    }
}

// MARK: - 榜单模型与取数

protocol ChipLabel {
    var label: String { get }
}

enum ChartKind: String, CaseIterable, Identifiable, ChipLabel {
    case free = "topfreeapplications"
    case paid = "toppaidapplications"
    case grossing = "topgrossingapplications"
    var id: String { rawValue }
    var label: String {
        switch self {
        case .free: return "免费榜"
        case .paid: return "付费榜"
        case .grossing: return "畅销榜"
        }
    }
}

enum Genre: Int, CaseIterable, Identifiable, ChipLabel {
    case all = 0
    case games = 6014
    case social = 6005
    case tools = 6002
    case entertainment = 6016
    case productivity = 6007
    var id: Int { rawValue }
    var label: String {
        switch self {
        case .all: return "全部"
        case .games: return "游戏"
        case .social: return "社交"
        case .tools: return "工具"
        case .entertainment: return "娱乐"
        case .productivity: return "效率"
        }
    }
}

struct ChartApp: Identifiable, Equatable {
    let id: String
    let name: String
    let iconURL: String
    let category: String
    let priceText: String
}

struct RecentApp: Codable, Identifiable {
    let id: String
    let name: String
    let iconURL: String
    let date: Date

    static func load() -> [RecentApp] {
        guard let data = UserDefaults.standard.data(forKey: "halo.recentApps.v1"),
              let decoded = try? JSONDecoder().decode([RecentApp].self, from: data)
        else { return [] }
        return decoded
    }

    static func save(_ items: [RecentApp]) {
        if let data = try? JSONEncoder().encode(items) {
            UserDefaults.standard.set(data, forKey: "halo.recentApps.v1")
        }
    }
}

enum ChartService {
    static func fetch(country: String, kind: ChartKind,
                      genre: Genre, limit: Int) async throws -> [ChartApp] {
        var path = "https://itunes.apple.com/\(country)/rss/\(kind.rawValue)/limit=\(limit)"
        if genre != .all { path += "/genre=\(genre.rawValue)" }
        path += "/json"
        guard let url = URL(string: path) else { throw URLError(.badURL) }
        let (data, _) = try await URLSession.shared.data(from: url)
        let decoded = try JSONDecoder().decode(RSSFeed.self, from: data)
        return decoded.feed.entry.map { entry in
            ChartApp(
                id: entry.id.attributes.imId,
                name: entry.name.label,
                iconURL: entry.image.last?.label ?? "",
                category: entry.category.attributes.label,
                priceText: entry.price.label == "Get" || entry.price.label.isEmpty
                    ? "获取" : entry.price.label)
        }
    }

    private struct RSSFeed: Decodable {
        let feed: Feed
        struct Feed: Decodable { let entry: [Entry] }
        struct Entry: Decodable {
            let name: Label
            let image: [Label]
            let id: IDField
            let price: Label
            let category: Category
            enum CodingKeys: String, CodingKey {
                case name = "im:name"
                case image = "im:image"
                case id
                case price = "im:price"
                case category
            }
        }
        struct Label: Decodable { let label: String }
        struct IDField: Decodable {
            let attributes: Attributes
            struct Attributes: Decodable {
                let imId: String
                enum CodingKeys: String, CodingKey { case imId = "im:id" }
            }
        }
        struct Category: Decodable {
            let attributes: Attributes
            struct Attributes: Decodable { let label: String }
        }
    }
}
