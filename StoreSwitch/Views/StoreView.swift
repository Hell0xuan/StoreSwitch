import ApplePackage
import SwiftUI
import UIKit

/// 账号页：添加账号，点一下复制账号密码。商店功能已去掉。
struct StoreView: View {
    @EnvironmentObject private var manager: StoreManager
    @State private var copiedEmail: String? = nil
    @State private var showingLogin = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                PageHeader(eyebrow: "Halo / Accounts", title: "账号") {
                    Button { showingLogin = true } label: {
                        Image(systemName: "plus")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(width: 40, height: 40)
                            .background(Circle().fill(OrbitColor.primary))
                    }
                    .buttonStyle(OrbitCardButtonStyle())
                    .accessibilityLabel("添加账号")
                }
                if manager.accounts.isEmpty {
                    OrbitEmptyState(
                        eyebrow: "Accounts / Halo",
                        headline: "还没有账号",
                        message: "点右上 + 添加账号，之后点一下就能复制账号密码。")
                } else {
                    ScrollView {
                        VStack(spacing: OrbitSpace.md) {
                            ForEach(manager.accounts, id: \.email) { account in
                                accountCard(account)
                            }
                        }
                        .padding(.horizontal, OrbitSpace.lg)
                        .padding(.bottom, 16)
                    }
                }
            }
            .background { OrbitBackground() }
            .toolbar(.hidden, for: .navigationBar)
            .sheet(isPresented: $showingLogin) { LoginView().haloSheet() }
        }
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
                    Text("\(account.regionDisplayName)账号")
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
            Button {
                UIPasteboard.general.string = "\(account.email)\n\(account.password)"
                withAnimation(OrbitMotion.slide) { copiedEmail = account.email }
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) {
                    if copiedEmail == account.email { copiedEmail = nil }
                }
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: copiedEmail == account.email ? "checkmark" : "doc.on.doc")
                        .font(.system(size: 13, weight: .bold))
                    Text(copiedEmail == account.email ? "已复制" : "复制账号密码")
                        .font(.system(size: 13, weight: .bold))
                }
                .foregroundStyle(Color.white)
                .frame(maxWidth: .infinity)
                .frame(height: 40)
                .background(Capsule().fill(
                    copiedEmail == account.email ? OrbitColor.success : OrbitColor.primary))
            }
            .buttonStyle(OrbitCardButtonStyle())
        }
        .padding(OrbitSpace.lg)
        .frame(maxWidth: .infinity, alignment: .leading)
        .modifier(AccountCardSurface(isCurrent: isCurrent))
        .contentShape(Rectangle())

        .contextMenu {
            Button(role: .destructive) { manager.deleteAccount(account) } label: {
                Label("删除账号", systemImage: "trash")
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
