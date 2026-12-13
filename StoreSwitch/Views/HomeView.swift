import SwiftUI

/// 工作站首页：多功能入口平铺，当前账号状态一眼可见。
struct HomeView: View {
    @Binding var selectedTab: Int
    @EnvironmentObject private var manager: StoreManager
    @StateObject private var clipboard = ClipboardStore()
    @StateObject private var subscriptions = SubscriptionStore()
    @State private var showingClipboard = false
    @State private var showingSubscriptions = false
    @State private var appeared = false

    private var activeDownloads: Int {
        manager.downloads.filter {
            switch $0.state {
            case .readyToInstall, .failed: return false
            default: return true
            }
        }.count
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    PageHeader(eyebrow: "Halo / Station", title: "工作站")
                    accountCard
                        .padding(.horizontal, 16)
                        .staggerIn(index: 0, appeared: appeared)
                    moduleGrid
                        .padding(.horizontal, 16)
                        .staggerIn(index: 1, appeared: appeared)
                }
                .padding(.bottom, 24)
            }
            .background { OrbitBackground() }
            .toolbar(.hidden, for: .navigationBar)
            .sheet(isPresented: $showingClipboard) { ClipboardView() }
            .sheet(isPresented: $showingSubscriptions) { SubscriptionsView() }
            .onAppear {
                clipboard.syncFromPasteboard()
                DispatchQueue.main.async {
                    withAnimation(OrbitMotion.enter) { appeared = true }
                }
            }
        }
    }

    // MARK: - 当前账号状态卡

    private var accountCard: some View {
        Button {
            withAnimation(OrbitMotion.slide) { selectedTab = 1 }
        } label: {
            HStack(spacing: 14) {
                ZStack {
                    Circle()
                        .fill(OrbitColor.highlight)
                        .frame(width: 50, height: 50)
                    Text(manager.currentAccount?.countryCode ?? "—")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(OrbitColor.background)
                }
                VStack(alignment: .leading, spacing: 3) {
                    if let account = manager.currentAccount {
                        Text("\(account.regionDisplayName)商店")
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundStyle(OrbitColor.text)
                        Text(account.email)
                            .font(.system(size: 13))
                            .foregroundStyle(OrbitColor.muted)
                            .lineLimit(1)
                    } else {
                        Text("还没添加账号")
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundStyle(OrbitColor.text)
                        Text("点这里去商店页添加地区小号")
                            .font(.system(size: 13))
                            .foregroundStyle(OrbitColor.muted)
                    }
                }
                Spacer(minLength: 8)
                if manager.currentAccount != nil {
                    Text("当前账号")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(OrbitColor.background)
                        .padding(.horizontal, 12).padding(.vertical, 5)
                        .background(Capsule().fill(OrbitColor.highlight))
                }
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(OrbitColor.dim)
            }
            .glassCard()
            .overlay {
                RoundedRectangle(cornerRadius: 14)
                    .strokeBorder(OrbitColor.highlight, lineWidth: 1.5)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(OrbitCardButtonStyle())
    }

    // MARK: - 模块网格

    private var moduleGrid: some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 12),
                            GridItem(.flexible(), spacing: 12)],
                  spacing: 12) {
            moduleCard(icon: "bag",
                       title: "商店账号",
                       status: manager.currentAccount.map { "\($0.regionDisplayName)商店 · 点卡切换" }
                           ?? "添加地区小号") {
                withAnimation(OrbitMotion.slide) { selectedTab = 1 }
            }
            moduleCard(icon: "arrow.down.circle",
                       title: "下载",
                       status: activeDownloads > 0 ? "\(activeDownloads) 个进行中" : "暂无进行中") {
                withAnimation(OrbitMotion.slide) { selectedTab = 1 }
            }
            moduleCard(icon: "doc.on.clipboard",
                       title: "剪贴板",
                       status: clipboard.items.isEmpty ? "复制后自动收录"
                           : "已收录 \(clipboard.items.count) 条") {
                showingClipboard = true
            }
            moduleCard(icon: "calendar.badge.clock",
                       title: "订阅提醒",
                       status: "\(subscriptions.monthlyTotalText)/月 · \(subscriptions.subscriptions.count) 项") {
                showingSubscriptions = true
            }
        }
    }

    private func moduleCard(icon: String, title: String, status: String,
                            action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 10) {
                Image(systemName: icon)
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(OrbitColor.highlight)
                    .frame(width: 44, height: 44)
                    .background(Circle().fill(OrbitColor.surface3))
                    .overlay { Circle().strokeBorder(OrbitColor.line3, lineWidth: 1) }
                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(OrbitColor.text)
                    Text(status)
                        .font(.system(size: 12))
                        .foregroundStyle(OrbitColor.muted)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                }
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, minHeight: 118, alignment: .topLeading)
            .glassCard()
            .contentShape(Rectangle())
        }
        .buttonStyle(OrbitCardButtonStyle())
    }
}
