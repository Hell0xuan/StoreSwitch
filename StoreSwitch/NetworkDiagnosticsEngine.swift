import Darwin
import Foundation
import Network

struct ProbeResult: Identifiable, Equatable {
    let id = UUID()
    let name: String
    let urlString: String
    var latencyMs: Int?
    var statusCode: Int?
    var errorText: String?
    var testing = false
}

struct LANServiceItem: Identifiable, Hashable {
    var id: String { "\(name)-\(type)" }
    let name: String
    let type: String
}

private struct IPWhoResponse: Decodable {
    struct ConnectionInfo: Decodable {
        let isp: String?
        let org: String?
    }
    let success: Bool?
    let ip: String?
    let country: String?
    let region: String?
    let city: String?
    let connection: ConnectionInfo?
}

private struct IPifyResponse: Decodable {
    let ip: String
}

/// 网络诊断引擎：NWPathMonitor + getifaddrs 接口信息 + 公网 IP 归属 + HTTP 延迟探测 + Bonjour 局域网扫描。
@MainActor
final class NetworkDiagnosticsEngine: ObservableObject {
    @Published private(set) var connectionType = "检测中"
    @Published private(set) var isConnected = false
    @Published private(set) var isExpensive = false
    @Published private(set) var isConstrained = false
    @Published private(set) var localWiFiIP = "--"
    @Published private(set) var vpnActive = false

    @Published private(set) var publicIP = "待刷新"
    @Published private(set) var geoSummary = "--"
    @Published private(set) var isLoadingIP = false

    @Published var probes: [ProbeResult] = [
        ProbeResult(name: "Apple", urlString: "https://www.apple.com/library/test/success.html"),
        ProbeResult(name: "Cloudflare", urlString: "https://1.1.1.1/cdn-cgi/trace"),
        ProbeResult(name: "GitHub", urlString: "https://api.github.com"),
        ProbeResult(name: "百度", urlString: "https://www.baidu.com")
    ]

    @Published private(set) var lanServices: [LANServiceItem] = []
    @Published private(set) var isScanningLAN = false

    private var pathMonitor: NWPathMonitor?
    private let monitorQueue = DispatchQueue(label: "com.storeswitch.netdiag.monitor")
    private var browsers: [NWBrowser] = []

    func start() {
        startPathMonitor()
        refreshInterfaces()
        Task { await refreshAll() }
    }

    func stop() {
        pathMonitor?.cancel()
        pathMonitor = nil
        stopLANScan()
    }

    func refreshAll() async {
        refreshInterfaces()
        await withTaskGroup(of: Void.self) { group in
            group.addTask { await self.fetchPublicIP() }
            group.addTask { await self.runLatencyProbes() }
        }
    }

    func refreshInterfaces() {
        let info = Self.readInterfaceInfo()
        localWiFiIP = info.wifiIP
        vpnActive = info.vpnActive
    }

    func fetchPublicIP() async {
        isLoadingIP = true
        defer { isLoadingIP = false }

        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 8
        let session = URLSession(configuration: config)

        if let url = URL(string: "https://ipwho.is/"),
           let (data, _) = try? await session.data(from: url),
           let decoded = try? JSONDecoder().decode(IPWhoResponse.self, from: data),
           let ip = decoded.ip, !ip.isEmpty {
            publicIP = ip
            let parts = [decoded.country, decoded.city, decoded.connection?.isp ?? decoded.connection?.org]
                .compactMap { $0 }
                .filter { !$0.isEmpty }
            geoSummary = parts.isEmpty ? "已连接公网" : parts.joined(separator: " · ")
            return
        }

        if let url = URL(string: "https://api.ipify.org?format=json"),
           let (data, _) = try? await session.data(from: url),
           let decoded = try? JSONDecoder().decode(IPifyResponse.self, from: data) {
            publicIP = decoded.ip
            geoSummary = "公网出口"
            return
        }

        publicIP = "获取失败"
        geoSummary = "请检查网络或代理连接"
    }

    func runLatencyProbes() async {
        for index in probes.indices {
            probes[index].testing = true
            probes[index].errorText = nil
        }

        let targets = probes.map { ($0.id, $0.urlString) }
        await withTaskGroup(of: (UUID, Int?, Int?, String?).self) { group in
            for (id, urlStr) in targets {
                group.addTask {
                    await Self.measureHTTP(urlString: urlStr).mapTuple(id: id)
                }
            }
            for await (id, ms, code, err) in group {
                if let idx = probes.firstIndex(where: { $0.id == id }) {
                    probes[idx].testing = false
                    probes[idx].latencyMs = ms
                    probes[idx].statusCode = code
                    probes[idx].errorText = err
                }
            }
        }
    }

    func testCustomTarget(_ raw: String) async {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let normalized = (trimmed.hasPrefix("http://") || trimmed.hasPrefix("https://"))
            ? trimmed
            : "https://\(trimmed)"
        guard let url = URL(string: normalized), let host = url.host else { return }

        var probe = ProbeResult(name: host, urlString: normalized, testing: true)
        probes.insert(probe, at: 0)
        let measured = await Self.measureHTTP(urlString: normalized)
        if let idx = probes.firstIndex(where: { $0.id == probe.id }) {
            probe.testing = false
            probe.latencyMs = measured.ms
            probe.statusCode = measured.code
            probe.errorText = measured.error
            probes[idx] = probe
        }
    }

    func startLANScan() {
        stopLANScan()
        lanServices = []
        isScanningLAN = true

        let serviceTypes = ["_http._tcp", "_airplay._tcp", "_ssh._tcp"]
        for serviceType in serviceTypes {
            let browser = NWBrowser(for: .bonjour(type: serviceType, domain: "local."), using: .tcp)
            browser.browseResultsChangedHandler = { [weak self] results, _ in
                let mapped: [LANServiceItem] = results.compactMap { result in
                    if case let .service(name, type, _, _) = result.endpoint {
                        return LANServiceItem(name: name, type: type)
                    }
                    return nil
                }
                Task { @MainActor [weak self] in
                    guard let self else { return }
                    var merged = Set(self.lanServices)
                    for item in mapped { merged.insert(item) }
                    self.lanServices = Array(merged).sorted { $0.name < $1.name }
                }
            }
            browser.start(queue: monitorQueue)
            browsers.append(browser)
        }
    }

    func stopLANScan() {
        for browser in browsers {
            browser.cancel()
        }
        browsers.removeAll()
        isScanningLAN = false
    }

    // MARK: - Private Helpers

    private func startPathMonitor() {
        pathMonitor?.cancel()
        let monitor = NWPathMonitor()
        monitor.pathUpdateHandler = { [weak self] path in
            let connected = path.status == .satisfied
            let typeText: String
            if !connected {
                typeText = "未连接"
            } else if path.usesInterfaceType(.wifi) {
                typeText = "Wi-Fi"
            } else if path.usesInterfaceType(.cellular) {
                typeText = "蜂窝网络"
            } else if path.usesInterfaceType(.wiredEthernet) {
                typeText = "有线网络"
            } else {
                typeText = "其他网络"
            }
            let expensive = path.isExpensive
            let constrained = path.isConstrained
            Task { @MainActor [weak self] in
                self?.isConnected = connected
                self?.connectionType = typeText
                self?.isExpensive = expensive
                self?.isConstrained = constrained
                self?.refreshInterfaces()
            }
        }
        monitor.start(queue: monitorQueue)
        pathMonitor = monitor
    }

    private static func readInterfaceInfo() -> (wifiIP: String, vpnActive: Bool) {
        var ifaddr: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&ifaddr) == 0, let first = ifaddr else {
            return ("--", false)
        }
        defer { freeifaddrs(ifaddr) }

        var wifiIP = "--"
        var vpnActive = false

        var ptr: UnsafeMutablePointer<ifaddrs>? = first
        while let cur = ptr {
            let flags = Int32(cur.pointee.ifa_flags)
            let isUp = (flags & IFF_UP) != 0
            let name = String(cString: cur.pointee.ifa_name)

            if isUp && (name.hasPrefix("utun") || name.hasPrefix("ppp") || name.hasPrefix("ipsec")) {
                vpnActive = true
            }

            if isUp,
               name == "en0",
               let addr = cur.pointee.ifa_addr,
               addr.pointee.sa_family == UInt8(AF_INET) {
                var host = [CChar](repeating: 0, count: Int(NI_MAXHOST))
                if getnameinfo(addr, socklen_t(addr.pointee.sa_len),
                               &host, socklen_t(host.count),
                               nil, 0, NI_NUMERICHOST) == 0 {
                    wifiIP = String(cString: host)
                }
            }
            ptr = cur.pointee.ifa_next
        }
        return (wifiIP, vpnActive)
    }
}

private extension TupleConvertible {
    func mapTuple(id: UUID) -> (UUID, Int?, Int?, String?) {
        (id, ms, code, error)
    }
}

private protocol TupleConvertible {
    var ms: Int? { get }
    var code: Int? { get }
    var error: String? { get }
}

private struct ProbeMeasurement: TupleConvertible {
    let ms: Int?
    let code: Int?
    let error: String?
}

private extension NetworkDiagnosticsEngine {
    nonisolated static func measureHTTP(urlString: String) async -> ProbeMeasurement {
        guard let url = URL(string: urlString) else {
            return ProbeMeasurement(ms: nil, code: nil, error: "无效链接")
        }
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 6
        config.urlCache = nil
        config.requestCachePolicy = .reloadIgnoringLocalCacheData
        let session = URLSession(configuration: config)

        var req = URLRequest(url: url)
        req.httpMethod = "HEAD"

        let start = CFAbsoluteTimeGetCurrent()
        do {
            let (_, response) = try await session.data(for: req)
            let elapsed = Int(((CFAbsoluteTimeGetCurrent() - start) * 1000).rounded())
            let code = (response as? HTTPURLResponse)?.statusCode
            return ProbeMeasurement(ms: max(1, elapsed), code: code, error: nil)
        } catch {
            return ProbeMeasurement(ms: nil, code: nil, error: error.localizedDescription)
        }
    }
}
