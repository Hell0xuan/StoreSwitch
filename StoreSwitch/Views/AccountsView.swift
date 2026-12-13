import ApplePackage
import SwiftUI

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
                            Text(errorText).font(.footnote).foregroundStyle(OrbitColor.danger)
                        }
                    }
                    Section {
                        Button {
                            Task { await submit() }
                        } label: {
                            HStack {
                                Spacer()
                                if working {
                                    ProgressView().tint(OrbitColor.primary)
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
