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

    private var canSubmit: Bool {
        !working && !email.isEmpty && !password.isEmpty && (!needsCode || code.count >= 6)
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                PageHeader(
                    eyebrow: needsCode ? "Halo / Verify" : "Halo / Sign In",
                    title: needsCode ? "输入验证码" : "添加账号"
                )

                ScrollView {
                    VStack(spacing: OrbitSpace.md) {
                        GlassInputContainer(label: "Apple ID 邮箱") {
                            TextField("name@example.com", text: $email)
                                .keyboardType(.emailAddress)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                                .disabled(needsCode)
                        }

                        GlassInputContainer(label: "登录密码") {
                            SecureField("输入密码", text: $password)
                                .disabled(needsCode)
                        }

                        if needsCode {
                            GlassInputContainer(label: "双重认证验证码", trailingHint: "6 位数字") {
                                TextField("000000", text: $code)
                                    .keyboardType(.numberPad)
                                    .monospacedDigit()
                            }
                            .transition(.move(edge: .top).combined(with: .opacity))
                        }

                        HStack(spacing: 8) {
                            Image(systemName: needsCode ? "lock.shield.fill" : "checkmark.shield.fill")
                                .font(.system(size: 13))
                                .foregroundStyle(OrbitColor.primary)
                            Text(needsCode
                                 ? "验证码已发到该账号的受信任设备，填好后点击验证。"
                                 : "只登外区小号，不要登主力号。会话仅存本机钥匙串。")
                                .font(.system(size: 12.5))
                                .foregroundStyle(OrbitColor.muted)
                            Spacer(minLength: 0)
                        }
                        .padding(.horizontal, 4)

                        if let errorText {
                            HStack(spacing: 8) {
                                Image(systemName: "exclamationmark.triangle.fill")
                                    .foregroundStyle(OrbitColor.danger)
                                Text(errorText)
                                    .font(.system(size: 13))
                                    .foregroundStyle(OrbitColor.danger)
                                Spacer(minLength: 0)
                            }
                            .glassCard(cornerRadius: 16, padding: OrbitSpace.md)
                        }
                    }
                    .padding(.horizontal, OrbitSpace.lg)
                    .padding(.bottom, 96)
                }
            }
            .background { OrbitBackground() }
            .toolbar(.hidden, for: .navigationBar)
            .safeAreaInset(edge: .bottom) {
                HStack(spacing: OrbitSpace.md) {
                    Button("取消") { dismiss() }
                        .buttonStyle(OrbitButtonStyle())
                        .frame(maxWidth: .infinity)

                    Button {
                        Task { await submit() }
                    } label: {
                        HStack(spacing: 6) {
                            if working {
                                ProgressView().tint(.white)
                            } else {
                                Text(needsCode ? "验证并登录" : "登录")
                            }
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(OrbitButtonStyle(prominent: true))
                    .disabled(!canSubmit)
                    .opacity(canSubmit ? 1 : 0.45)
                }
                .padding(.horizontal, OrbitSpace.lg)
                .padding(.vertical, 12)
                .background(.ultraThinMaterial)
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
