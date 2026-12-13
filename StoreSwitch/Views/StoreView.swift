import ApplePackage
import SwiftUI
import UIKit

/// 账号页：Clay 编辑级首屏摘要 + Liquid Glass 卡片与 Merge 复制按钮。
struct StoreView: View {
    @EnvironmentObject private var manager: StoreManager
    @State private var copiedEmail: String? = nil
    @State private var showingLogin = false
    @State private var scrolled = false
    @State private var rowsAppeared = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                PageHeader(eyebrow: "Halo / Accounts", title: "账号") {
                    CircleActionButton(systemImage: "plus", prominent: true, label: "添加账号") {
                        showingLogin = true
                    }
                }
                .glassHeader(scrolled: scrolled)

                if manager.accounts.isEmpty {
                    OrbitEmptyState(
                        eyebrow: "Accounts / Halo",
                        headline: "还没有地区账号",
                        message: "添加多区 Apple ID 小号后，点按切换当前，一键复制账号密码。"
                    ) {
                        Button {
                            showingLogin = true
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: "plus")
                                    .font(.system(size: 13, weight: .bold))
                                Text("添加账号")
                            }
                        }
                        .buttonStyle(OrbitButtonStyle(prominent: true))
                    }
                } else {
                    ScrollView {
                        VStack(alignment: .leading, spacing: OrbitSpace.lg) {
                            heroSummary

                            SectionHeader(
                                index: "01",
                                title: "已存小号",
                                trailing: "\(manager.accounts.count)"
                            )

                            LazyVStack(spacing: OrbitSpace.md) {
                                ForEach(Array(manager.accounts.enumerated()), id: \.element.email) { index, account in
                                    accountCard(account)
                                        .staggerIn(index: index, appeared: rowsAppeared)
                                }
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
            .toolbar(.hidden, for: .navigationBar)
            .sheet(isPresented: $showingLogin) { LoginView().haloSheet() }
            .onAppear {
                DispatchQueue.main.async {
                    withAnimation(OrbitMotion.enter) { rowsAppeared = true }
                }
            }
        }
    }

    private var heroSummary: some View {
        ClayHeroCard {
            HStack(alignment: .center, spacing: OrbitSpace.md) {
                VStack(alignment: .leading, spacing: 6) {
                    MicroLabel(text: "Vault / Keychain", color: OrbitColor.muted)
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(String(format: "%02d", manager.accounts.count))
                            .font(OrbitType.heroDisplay)
                            .tracking(-1.2)
                            .monospacedDigit()
                            .foregroundStyle(OrbitColor.text)
                            .contentTransition(.numericText(value: Double(manager.accounts.count)))
                        Text("个地区账号")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(OrbitColor.muted)
                    }
                    Text("点按卡片切换当前 · 会话仅存本机钥匙串")
                        .font(.system(size: 12))
                        .foregroundStyle(OrbitColor.dim)
                }
                Spacer(minLength: 0)
                if let current = manager.currentAccount {
                    StatusPill(
                        text: "当前 · \(current.regionDisplayName)",
                        systemImage: "checkmark.circle.fill",
                        color: OrbitColor.primary,
                        filled: true
                    )
                }
            }
        }
    }

    private func accountCard(_ account: Account) -> some View {
        let isCurrent = manager.currentAccount?.email == account.email
        let isCopied = copiedEmail == account.email

        return VStack(alignment: .leading, spacing: OrbitSpace.md) {
            HStack(spacing: OrbitSpace.md) {
                Text(account.countryCode)
                    .font(.system(size: 13, weight: .bold))
                    .monospacedDigit()
                    .foregroundStyle(isCurrent ? Color.white : OrbitColor.primary)
                    .frame(width: 44, height: 44)
                    .background {
                        Circle().fill(isCurrent ? OrbitColor.primary : OrbitColor.primarySoft)
                    }
                    .overlay {
                        Circle().strokeBorder(
                            isCurrent ? Color.white.opacity(0.35) : OrbitColor.primary.opacity(0.18),
                            lineWidth: 1
                        )
                    }

                VStack(alignment: .leading, spacing: 3) {
                    Text("\(account.regionDisplayName)账号")
                        .font(OrbitType.headline)
                        .foregroundStyle(OrbitColor.text)
                        .lineLimit(1)
                    Text(account.email)
                        .font(OrbitType.caption)
                        .monospaced()
                        .foregroundStyle(OrbitColor.muted)
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
                if isCurrent {
                    StatusPill(
                        text: "当前",
                        systemImage: "checkmark",
                        color: OrbitColor.primary,
                        filled: true
                    )
                }
            }
            .contentShape(Rectangle())
            .onTapGesture {
                withAnimation(OrbitMotion.slide) {
                    manager.switchTo(account)
                }
            }

            GlassActionButton(
                title: "复制账号密码",
                systemImage: "doc.on.doc",
                successTitle: "已复制账号密码",
                successSystemImage: "checkmark",
                isSuccess: isCopied
            ) {
                copyText("\(account.email)\n\(account.password)", for: account)
            }
        }
        .padding(OrbitSpace.lg)
        .frame(maxWidth: .infinity, alignment: .leading)
        .modifier(AccountCardSurface(isCurrent: isCurrent))
        .contextMenu {
            Button {
                copyText("\(account.email)\n\(account.password)", for: account)
            } label: {
                Label("复制账号密码", systemImage: "doc.on.doc")
            }
            Button {
                UIPasteboard.general.string = account.email
            } label: {
                Label("仅复制邮箱", systemImage: "envelope")
            }
            Button {
                UIPasteboard.general.string = account.password
            } label: {
                Label("仅复制密码", systemImage: "key")
            }
            if !isCurrent {
                Button {
                    withAnimation(OrbitMotion.slide) {
                        manager.switchTo(account)
                    }
                } label: {
                    Label("设为当前账号", systemImage: "checkmark.circle")
                }
            }
            Divider()
            Button(role: .destructive) {
                manager.deleteAccount(account)
            } label: {
                Label("删除账号", systemImage: "trash")
            }
        }
    }

    private func copyText(_ text: String, for account: Account) {
        UIPasteboard.general.string = text
        withAnimation(OrbitMotion.morph) { copiedEmail = account.email }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) {
            if copiedEmail == account.email {
                withAnimation(OrbitMotion.exit) { copiedEmail = nil }
            }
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
                        .fill(.ultraThinMaterial)
                        .overlay {
                            RoundedRectangle(cornerRadius: OrbitRadius.card, style: .continuous)
                                .fill(Color.white.opacity(0.62))
                        }
                }
                .overlay {
                    RoundedRectangle(cornerRadius: OrbitRadius.card, style: .continuous)
                        .strokeBorder(
                            LinearGradient(
                                colors: [
                                    Color.white.opacity(0.95),
                                    Color.white.opacity(0.32),
                                    OrbitColor.line2.opacity(0.62)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 1
                        )
                }
                .shadow(color: Color(red: 0.10, green: 0.16, blue: 0.32).opacity(0.06), radius: 14, y: 5)
        }
    }
}
