import ApplePackage
import SwiftUI
import UIKit

struct AccountsView: View {
    @EnvironmentObject private var manager: StoreManager
    @State private var showingLogin = false
    @State private var rowsAppeared = false
    @Namespace private var pillNamespace

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                PageHeader(eyebrow: "Halo / Accounts", title: "账号") {
                    Button { showingLogin = true } label: {
                        Image(systemName: "plus")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundStyle(OrbitColor.background)
                            .frame(width: 40, height: 40)
                            .background(Circle().fill(OrbitColor.highlight))
                            .overlay { Circle().strokeBorder(Color.white.opacity(0.9), lineWidth: 1) }
                    }
                    .buttonStyle(OrbitCardButtonStyle())
                    .accessibilityLabel("添加账号")
                }
                content
            }
            .background { OrbitBackground() }
            .toolbar(.hidden, for: .navigationBar)
            .sheet(isPresented: $showingLogin) { LoginView() }
            .onAppear {
                DispatchQueue.main.async {
                    withAnimation(OrbitMotion.enter) { rowsAppeared = true }
                }
            }
        }
    }

    @ViewBuilder
    private var content: some View {
        if manager.accounts.isEmpty {
            OrbitEmptyState(
                eyebrow: "One Tap Switch",
                headline: "点一下，换个商店",
                message: "添加地区小号后，点账号卡即切换。只用小号，不要登主力 Apple ID。") {
                Button("添加账号") { showingLogin = true }
                    .buttonStyle(OrbitButtonStyle(prominent: true))
            }
        } else {
            List {
                Section {
                    ForEach(Array(manager.accounts.enumerated()), id: \.element.email) { index, account in
                        accountRow(account)
                            .staggerIn(index: index, appeared: rowsAppeared)
                            .orbitRow()
                    }
                    .onDelete { offsets in
                        offsets.map { manager.accounts[$0] }.forEach { manager.deleteAccount($0) }
                    }
                } header: {
                    MicroLabel(text: "Tap Card To Switch")
                        .padding(.bottom, 4)
                } footer: {
                    Text("只用小号，不要登主力 Apple ID。密码与会话只存在本机 Keychain，不上传任何服务器。切换只影响本 App 内的商店，不退系统 iCloud 和 App Store 主账号。")
                        .font(.system(size: 12))
                        .foregroundStyle(OrbitColor.dim)
                        .lineSpacing(4)
                        .padding(.top, 8)
                }
            }
            .listStyle(.plain)
            .orbitListStyle()
        }
    }

    private func accountRow(_ account: Account) -> some View {
        let isCurrent = manager.currentAccount?.email == account.email
        return Button {
            withAnimation(OrbitMotion.slide) { manager.switchTo(account) }
        } label: {
            HStack(spacing: 14) {
                ZStack {
                    Circle()
                        .fill(isCurrent ? OrbitColor.highlight : OrbitColor.surface3)
                        .frame(width: 50, height: 50)
                    Circle()
                        .strokeBorder(isCurrent ? Color.white.opacity(0.9) : OrbitColor.line3,
                                      lineWidth: 1)
                        .frame(width: 50, height: 50)
                    Text(account.countryCode)
                        .font(.system(size: 13, weight: .bold))
                        .monospacedDigit()
                        .foregroundStyle(isCurrent ? OrbitColor.background : OrbitColor.highlight)
                }
                VStack(alignment: .leading, spacing: 3) {
                    Text("\(account.regionDisplayName)商店")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(OrbitColor.text)
                    Text(account.email)
                        .font(.system(size: 13))
                        .foregroundStyle(OrbitColor.muted)
                        .lineLimit(1)
                }
                Spacer(minLength: 8)
                if isCurrent {
                    // 黑白反转即强调；matchedGeometry 让胶囊在卡间滑动
                    Text("当前")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(OrbitColor.background)
                        .padding(.horizontal, 12).padding(.vertical, 5)
                        .background(Capsule().fill(OrbitColor.highlight))
                        .matchedGeometryEffect(id: "currentPill", in: pillNamespace)
                } else {
                    MicroLabel(text: account.countryCode, color: OrbitColor.dim)
                }
            }
            .glassCard()
            .contentShape(Rectangle())
        }
        .buttonStyle(OrbitCardButtonStyle())
        .contextMenu {
            Button { manager.switchTo(account) } label: {
                Label("切换到此商店", systemImage: "arrow.left.arrow.right")
            }
            Button {
                // 系统账号切换只能在苹果界面完成：复制邮箱并直达账号页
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
}

struct LoginView: View {
    @EnvironmentObject private var manager: StoreManager
    @Environment(\.dismiss) private var dismiss

    @State private var email = ""
    @State private var password = ""
    @State private var code = ""
    @State private var needsCode = false
    @State private var working = false
    @State private var errorText: String?
    @State private var session: Authenticator?

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                PageHeader(eyebrow: needsCode ? "Halo / Verify" : "Halo / Sign In",
                           title: needsCode ? "输入验证码" : "添加账号")
                Form {
                    Section {
                        TextField("Apple ID 邮箱", text: $email)
                            .keyboardType(.emailAddress)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .disabled(needsCode)
                        SecureField("密码", text: $password)
                            .disabled(needsCode)
                        if needsCode {
                            TextField("双重认证验证码（6 位）", text: $code)
                                .keyboardType(.numberPad)
                                .monospacedDigit()
                        }
                    } footer: {
                        Text(needsCode
                             ? "验证码已发到该账号的受信任设备，填好点登录。"
                             : "只登小号，不要登主力号。密码只存本机 Keychain。")
                            .foregroundStyle(OrbitColor.dim)
                    }
                    if let errorText {
                        Section {
                            Text(errorText).font(.footnote).foregroundStyle(.red)
                        }
                    }
                    Section {
                        Button {
                            Task { await submit() }
                        } label: {
                            HStack {
                                Spacer()
                                if working {
                                    ProgressView().tint(OrbitColor.highlight)
                                } else {
                                    Text(needsCode ? "验证并登录" : "登录")
                                        .font(.system(size: 16, weight: .semibold))
                                }
                                Spacer()
                            }
                        }
                        .disabled(working || email.isEmpty || password.isEmpty
                                  || (needsCode && code.count < 6))
                    }
                }
                .scrollContentBackground(.hidden)
            }
            .background { OrbitBackground() }
            .toolbar(.hidden, for: .navigationBar)
            .safeAreaInset(edge: .bottom) {
                Button("取消") { dismiss() }
                    .buttonStyle(OrbitButtonStyle())
                    .padding(.bottom, 12)
            }
        }
    }

    private func submit() async {
        working = true
        errorText = nil
        defer { working = false }
        do {
            if session == nil {
                session = try await manager.makeLoginSession()
            }
            guard let session else { return }
            try await manager.login(
                email: email.trimmingCharacters(in: .whitespaces),
                password: password,
                code: needsCode ? code.trimmingCharacters(in: .whitespaces) : "",
                session: session)
            dismiss()
        } catch is AuthenticationError {
            // 同一 session 继续等验证码（ApplePackage 要求复用实例）
            withAnimation(OrbitMotion.slide) { needsCode = true }
            errorText = nil
        } catch {
            errorText = manager.chineseMessage(for: error)
            if !needsCode { session = nil }
        }
    }
}
