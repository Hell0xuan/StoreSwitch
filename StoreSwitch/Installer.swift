// 本机 OTA 安装器，适配移植自 Asspp（MIT License, Copyright (c) 2025 Lakr Aream）
// 的 Backend/Installer 实现：App 内起本地 HTTPS 服务（Vapor/SwiftNIO），
// 用 app.localhost.qaq.wiki 证书提供 manifest 与 IPA，再以 itms-services 触发系统安装。
// 证书文件来自 Asspp 仓库 Certificates/localhost.qaq.wiki/，出处见 LICENSE-NOTICES.md。

import Foundation
import NIOSSL
import UIKit
import Vapor

final class LocalInstaller: @unchecked Sendable {
    static let sni = "app.localhost.qaq.wiki"

    let id = UUID()
    let port = Int.random(in: 4000 ... 8000)
    private let bundleID: String
    private let version: String
    private let title: String
    private let packagePath: URL
    private var app: Application?

    /// 状态文案回调（已切回主线程）
    var onStatus: (@Sendable (String) -> Void)?

    init(bundleID: String, version: String, title: String, packagePath: URL) {
        self.bundleID = bundleID
        self.version = version
        self.title = title
        self.packagePath = packagePath
    }

    var plistEndpoint: URL {
        var comps = URLComponents()
        comps.scheme = "https"
        comps.host = Self.sni
        comps.path = "/\(id).plist"
        comps.port = port
        return comps.url!
    }

    var payloadEndpoint: URL {
        var comps = URLComponents()
        comps.scheme = "https"
        comps.host = Self.sni
        comps.path = "/\(id).ipa"
        comps.port = port
        return comps.url!
    }

    /// itms-services 安装链接，打开后系统弹出安装确认
    var iTunesLink: URL {
        var comps = URLComponents()
        comps.scheme = "itms-services"
        comps.path = "/"
        comps.queryItems = [
            URLQueryItem(name: "action", value: "download-manifest"),
            URLQueryItem(name: "url", value: plistEndpoint.absoluteString),
        ]
        return comps.url!
    }

    private var manifestData: Data {
        let manifest: [String: Any] = [
            "items": [[
                "assets": [
                    ["kind": "software-package", "url": payloadEndpoint.absoluteString],
                ],
                "metadata": [
                    "bundle-identifier": bundleID,
                    "bundle-version": version,
                    "kind": "software",
                    "title": title,
                ],
            ]],
        ]
        return (try? PropertyListSerialization.data(
            fromPropertyList: manifest, format: .xml, options: .zero)) ?? Data()
    }

    func start() async throws {
        let app = try await Self.makeApp(port: port, secured: true)
        self.app = app
        let manifest = manifestData
        let packagePath = self.packagePath
        let plistPath = plistEndpoint.path
        let payloadPath = payloadEndpoint.path
        let onStatus = self.onStatus

        app.get("*") { req async throws -> Response in
            switch req.url.path {
            case "/ping":
                return Response(status: .ok, body: .init(string: "pong"))
            case plistPath:
                onStatus?("系统正在读取安装清单…")
                return Response(status: .ok, headers: ["Content-Type": "text/xml"],
                                body: .init(data: manifest))
            case payloadPath:
                onStatus?("系统正在下载安装包…")
                return try await req.fileio.asyncStreamFile(at: packagePath.path, chunkSize: 64 * 1024) { result in
                    switch result {
                    case .success:
                        onStatus?("安装包已传输，等待系统安装完成")
                    case .failure(let error):
                        onStatus?("传输失败：\(error.localizedDescription)")
                    }
                }
            default:
                return Response(status: .notFound)
            }
        }
        try app.server.start()
    }

    func stop() {
        guard let app, !app.didShutdown else { return }
        Task.detached {
            await app.server.shutdown()
            try? await app.asyncShutdown()
        }
    }

    // MARK: - Vapor 配置（适配自 Asspp Installer+App / Installer+TLS）

    static func makeApp(port: Int, secured: Bool) async throws -> Application {
        let app = try await Application.make()
        app.threadPool = .init(numberOfThreads: 1)
        if secured {
            app.http.server.configuration.tlsConfiguration = try setupTLS()
        }
        app.http.server.configuration.hostname = sni
        app.http.server.configuration.tcpNoDelay = true
        app.http.server.configuration.address = .hostname("0.0.0.0", port: port)
        app.http.server.configuration.port = port
        app.routes.defaultMaxBodySize = "128mb"
        app.routes.caseInsensitive = false
        return app
    }

    private static func certURL(_ name: String) -> URL? {
        let encoded: String
        switch name {
        case "rootCA": encoded = EmbeddedCerts.rootCA
        case "localhost.qaq.wiki": encoded = EmbeddedCerts.serverCert
        case "localhost.qaq.wiki-key": encoded = EmbeddedCerts.serverKey
        default: return nil
        }
        guard let data = Data(base64Encoded: encoded) else { return nil }
        let dir = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("certs", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let url = dir.appendingPathComponent(name + ".pem")
        try? data.write(to: url)
        return url
    }

    static func setupTLS() throws -> TLSConfiguration {
        guard let crt = certURL("localhost.qaq.wiki"),
              let pem = certURL("localhost.qaq.wiki-key") else {
            throw NSError(domain: "LocalInstaller", code: 0, userInfo: [
                NSLocalizedDescriptionKey: "证书文件缺失，无法启动本地安装服务",
            ])
        }
        return try TLSConfiguration.makeServerConfiguration(
            certificateChain: NIOSSLCertificate.fromPEMFile(crt.path)
                .map { NIOSSLCertificateSource.certificate($0) },
            privateKey: NIOSSLPrivateKeySource.privateKey(
                NIOSSLPrivateKey(file: pem.path, format: .pem)))
    }

    // MARK: - CA 证书分发（用户首次安装需信任此 CA）

    private nonisolated(unsafe) static var caServer: Application?
    private(set) nonisolated(unsafe) static var caURL: URL?

    /// 启动本地 HTTP 服务分发 rootCA.pem，返回 Safari 可打开的地址。
    /// 流程：Safari 打开 -> 允许下载描述文件 -> 设置里安装 -> 通用/关于本机/证书信任设置里开启完全信任。
    static func startCAServer() async throws -> URL {
        if let caURL { return caURL }
        guard let ca = certURL("rootCA") else {
            throw NSError(domain: "LocalInstaller", code: 1, userInfo: [
                NSLocalizedDescriptionKey: "CA 证书文件缺失",
            ])
        }
        let port = Int.random(in: 4000 ... 8000)
        let app = try await makeApp(port: port, secured: false)
        caServer = app
        app.get("*") { req async throws -> Response in
            try await req.fileio.asyncStreamFile(at: ca.path, chunkSize: 64 * 1024)
        }
        try app.server.start()
        var comps = URLComponents()
        comps.scheme = "http"
        comps.host = "localhost"
        comps.port = port
        comps.path = "/ca.crt"
        let url = comps.url!
        caURL = url
        return url
    }
}
