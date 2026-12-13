import ApplePackage
import Foundation
import UIKit

@MainActor
final class StoreManager: ObservableObject {
    @Published private(set) var accounts: [Account] = []
    @Published private(set) var currentEmail: String?
    @Published var lastError: String?


    var currentAccount: Account? {
        accounts.first { $0.email == currentEmail } ?? accounts.first
    }

    init() {
        setupDeviceIdentifier()
        loadAccounts()
    }

    // MARK: - 设备标识（必须在任何网络请求前设置并持久化，否则账号可能被锁）

    private func setupDeviceIdentifier() {
        if let data = Keychain.load(key: "deviceIdentifier"),
           let saved = String(data: data, encoding: .utf8), saved.count == 12 {
            Configuration.deviceIdentifier = saved
        } else {
            let generated = DeviceIdentifier.random()
            Keychain.save(Data(generated.utf8), key: "deviceIdentifier")
            Configuration.deviceIdentifier = generated
        }
    }

    // MARK: - 账号存储（Keychain）

    private func loadAccounts() {
        if let data = Keychain.load(key: "accounts"),
           let decoded = try? JSONDecoder().decode([Account].self, from: data) {
            accounts = decoded
        }
        currentEmail = UserDefaults.standard.string(forKey: "currentEmail")
        if currentAccount == nil { currentEmail = accounts.first?.email }
    }

    private func persistAccounts() {
        if let data = try? JSONEncoder().encode(accounts) {
            Keychain.save(data, key: "accounts")
        }
        UserDefaults.standard.set(currentEmail, forKey: "currentEmail")
    }

    func switchTo(_ account: Account) {
        currentEmail = account.email
        persistAccounts()
    }

    func deleteAccount(_ account: Account) {
        accounts.removeAll { $0.email == account.email }
        if currentEmail == account.email { currentEmail = accounts.first?.email }
        persistAccounts()
    }

    private func upsert(_ account: Account) {
        accounts.removeAll { $0.email == account.email }
        accounts.append(account)
        accounts.sort { $0.countryCode < $1.countryCode }
        currentEmail = account.email
        persistAccounts()
    }

    // MARK: - 登录（含双重认证：同一 Authenticator 实例复用）

    /// 返回需要验证码时抛出 AuthenticationError.verificationCodeRequired，
    /// 调用方保留 session，拿到验证码后用同一 session 再调 login。
    func login(email: String, password: String, code: String,
               session: Authenticator) async throws {
        let account = try await session.authenticate(email: email, password: password, code: code)
        upsert(account)
    }

    func makeLoginSession() async throws -> Authenticator {
        try await Authenticator()
    }

    /// 会话过期时用保存的密码+Cookie 静默刷新
    func refreshSession(_ account: Account) async throws {
        let renewed = try await Authenticator.authenticate(
            email: account.email, password: account.password, cookies: account.cookie)
        upsert(renewed)
    }

    func chineseMessage(for error: Error) -> String {
        if error is AuthenticationError {
            return "需要双重认证验证码"
        }
        let text = error.localizedDescription
        if text.contains("passwordToken") || text.contains("2034") || text.contains("2042") {
            return "登录会话已过期，请到「账号」页重新登录该账号"
        }
        return text
    }
}

