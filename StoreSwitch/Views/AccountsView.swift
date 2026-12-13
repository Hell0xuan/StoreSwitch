import ApplePackage
import SwiftUI

struct AccountsView: View {
    @EnvironmentObject private var manager: StoreManager
    @State private var showingLogin = false
    @Namespace private var pillNamespace

    var body: some View {
        NavigationStack {
            List {
                Section {
                    if manager.accounts.isEmpty {
                        Text("还没有账号，点右上角 + 添加一个地区小号。")
                            .foregroundStyle(.secondary)
                    }
                    ForEach(manager.accounts, id: \.email) { account in
                        accountRow(account)
                    }
                    .onDelete { offsets in
                        offsets.map { manager.accounts[$0] }.forEach { manager.deleteAccount($0) }
                    }
                } header: {
                    Text("点账号卡 = 一键切换到该地区商店")
                } footer: {
                    Text("只用小号，不要登主力 Apple ID。密码与会话只存在本机 Keychain，不上传任何服务器。切换只影响本 App 内的商店，不退系统 iCloud 和 App Store 主账号。")
                }
            }
            .orbitListStyle()
            .navigationTitle("账号")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showingLogin = true } label: { Image(systemName: "plus") }
                }
            }
            .sheet(isPresented: $showingLogin) { LoginView() }
        }
    }

    private func accountRow(_ account: Account) -> some View {
        let isCurrent = manager.currentAccount?.email == account.email
        return HStack(spacing: 12) {
            ZStack {
                Circle().fill(isCurrent ? Color.white : Color.white.opacity(0.14))
                    .frame(width: 44, height: 44)
                Text(account.countryCode)
                    .font(.caption.weight(.bold))
                    .foregroundStyle(isCurrent ? .black : .white)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text("\(account.regionDisplayName)商店").font(.headline)
                Text(account.email).font(.subheadline).foregroundStyle(.secondary)
            }
            Spacer()
            if isCurrent {
                Text("当前")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.black)
                    .padding(.horizontal, 10).padding(.vertical, 4)
                    .background(Capsule().fill(Color.white))
                    .matchedGeometryEffect(id: "currentPill", in: pillNamespace)
            }
        }
        .glassCard()
        .orbitRow()
        .contentShape(Rectangle())
        .onTapGesture {
            withAnimation(.spring(response: 0.42, dampingFraction: 0.78)) {
                manager.switchTo(account)
            }
        }
        .contextMenu {
            Button { manager.switchTo(account) } label: {
                Label("切换到此商店", systemImage: "arrow.left.arrow.right")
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
                    }
                } header: {
                    Text(needsCode ? "输入验证码" : "添加地区小号")
                } footer: {
                    Text(needsCode
                         ? "验证码已发到该账号的受信任设备，填好点登录。"
                         : "只登小号，不要登主力号。密码只存本机 Keychain。")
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
                            if working { ProgressView() } else { Text(needsCode ? "验证并登录" : "登录") }
                            Spacer()
                        }
                    }
                    .disabled(working || email.isEmpty || password.isEmpty
                              || (needsCode && code.count < 6))
                }
            }
            .navigationTitle("添加账号")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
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
            needsCode = true
            errorText = nil
        } catch {
            errorText = manager.chineseMessage(for: error)
            if !needsCode { session = nil }
        }
    }
}
