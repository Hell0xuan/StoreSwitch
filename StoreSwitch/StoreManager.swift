import ApplePackage
import Foundation
import UIKit

@MainActor
final class StoreManager: ObservableObject {
    @Published private(set) var accounts: [Account] = []
    @Published private(set) var currentEmail: String?
    @Published var downloads: [DownloadItem] = []
    @Published var lastError: String?

    private var installers: [UUID: LocalInstaller] = [:]
    private var backgroundTask: UIBackgroundTaskIdentifier = .invalid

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

    // MARK: - 搜索

    func search(term: String) async throws -> [Software] {
        guard let account = currentAccount else {
            throw ManagerError.noAccount
        }
        return try await Searcher.search(
            term: term, countryCode: account.countryCode, limit: 30)
    }

    // MARK: - 下载 + 安装管线

    func downloadAndInstall(_ software: Software) {
        guard let account = currentAccount else {
            lastError = ManagerError.noAccount.localizedDescription
            return
        }
        if downloads.contains(where: { $0.software.id == software.id && !isFinished($0.state) }) {
            return
        }
        let item = DownloadItem(software: software, accountEmail: account.email)
        downloads.insert(item, at: 0)
        let itemID = item.id

        Task {
            do {
                var working = account
                let output = try await fetchOutput(account: &working, software: software, itemID: itemID)
                // 回写可能更新的 Cookie
                if let idx = accounts.firstIndex(where: { $0.email == working.email }) {
                    accounts[idx] = working
                    persistAccounts()
                }
                let fileURL = try await downloadIPA(output: output, software: software, itemID: itemID)
                update(itemID) { $0.state = .injecting }
                try await SignatureInjector.inject(
                    sinfs: output.sinfs, iTunesMetadata: output.iTunesMetadata, into: fileURL.path)
                update(itemID) {
                    $0.fileURL = fileURL
                    $0.state = .readyToInstall
                }
                await install(itemID: itemID)
            } catch {
                update(itemID) { $0.state = .failed(chineseMessage(for: error)) }
            }
        }
    }

    /// 先请求下载；无许可且免费则获取许可后重试；付费未购直接报错。
    private func fetchOutput(account: inout Account, software: Software,
                             itemID: UUID) async throws -> DownloadOutput {
        do {
            return try await Download.download(account: &account, app: software)
        } catch ApplePackageError.licenseRequired {
            if (software.price ?? 0) > 0 {
                throw ManagerError.paidNotOwned
            }
            update(itemID) { $0.state = .preparing("获取许可") }
            try await Purchase.purchase(account: &account, app: software)
            update(itemID) { $0.state = .preparing("请求下载") }
            return try await Download.download(account: &account, app: software)
        }
    }

    private func downloadIPA(output: DownloadOutput, software: Software,
                             itemID: UUID) async throws -> URL {
        guard let url = URL(string: output.downloadURL) else { throw ManagerError.badURL }
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let dest = docs.appendingPathComponent("Downloads")
            .appendingPathComponent("\(software.bundleID)-\(output.bundleShortVersionString).ipa")
        update(itemID) { $0.state = .downloading(0) }
        let downloader = IPADownloader()
        return try await downloader.download(from: url, to: dest) { [weak self] fraction in
            Task { @MainActor in
                self?.update(itemID) { $0.state = .downloading(fraction) }
            }
        }
    }

    func install(itemID: UUID) async {
        guard let item = downloads.first(where: { $0.id == itemID }),
              let fileURL = item.fileURL else { return }
        do {
            update(itemID) { $0.state = .installing("启动本地安装服务") }
            let installer = LocalInstaller(
                bundleID: item.software.bundleID,
                version: item.software.version,
                title: item.software.name,
                packagePath: fileURL)
            installer.onStatus = { [weak self] text in
                Task { @MainActor in
                    self?.update(itemID) { $0.state = .installing(text) }
                }
            }
            try await installer.start()
            installers[itemID] = installer
            beginBackgroundTask()
            update(itemID) { $0.state = .installing("已唤起系统安装，请点「安装」") }
            await UIApplication.shared.open(installer.iTunesLink)
        } catch {
            update(itemID) { $0.state = .failed(chineseMessage(for: error)) }
        }
    }

    func removeDownload(_ item: DownloadItem) {
        installers[item.id]?.stop()
        installers[item.id] = nil
        if let fileURL = item.fileURL {
            try? FileManager.default.removeItem(at: fileURL)
        }
        downloads.removeAll { $0.id == item.id }
    }

    private func isFinished(_ state: DownloadState) -> Bool {
        switch state {
        case .readyToInstall, .failed: return true
        default: return false
        }
    }

    private func update(_ id: UUID, _ mutate: (inout DownloadItem) -> Void) {
        guard let idx = downloads.firstIndex(where: { $0.id == id }) else { return }
        mutate(&downloads[idx])
    }

    private func beginBackgroundTask() {
        if backgroundTask != .invalid {
            UIApplication.shared.endBackgroundTask(backgroundTask)
        }
        backgroundTask = UIApplication.shared.beginBackgroundTask(withName: "OrbitInstall") { [weak self] in
            guard let self, self.backgroundTask != .invalid else { return }
            UIApplication.shared.endBackgroundTask(self.backgroundTask)
            self.backgroundTask = .invalid
        }
    }

    func chineseMessage(for error: Error) -> String {
        if let managerError = error as? ManagerError {
            return managerError.localizedDescription
        }
        if error is AuthenticationError {
            return "需要双重认证验证码"
        }
        let text = error.localizedDescription
        if text.contains("passwordToken") || text.contains("2034") || text.contains("2042") {
            return "登录会话已过期，请到「账号」页重新登录该账号"
        }
        if text.contains("paid") || text.contains("Paid") {
            return "付费 App 不支持直接获取许可，请先在该区商店购买"
        }
        return text
    }
}

enum ManagerError: LocalizedError {
    case noAccount
    case paidNotOwned
    case badURL

    var errorDescription: String? {
        switch self {
        case .noAccount: return "还没有账号，先到「账号」页添加一个地区小号"
        case .paidNotOwned: return "这是付费 App 且当前账号未购买，无法下载"
        case .badURL: return "下载地址无效，请重试"
        }
    }
}
