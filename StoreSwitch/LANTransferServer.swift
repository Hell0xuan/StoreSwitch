import CoreImage
import CoreImage.CIFilterBuiltins
import Darwin
import Foundation
import SwiftUI
import Network
import UIKit

struct TransferFileItem: Identifiable, Hashable {
    var id: String { url.path }
    let name: String
    let url: URL
    let sizeBytes: Int64
    let modifiedDate: Date

    var formattedSize: String {
        ByteCountFormatter.string(fromByteCount: sizeBytes, countStyle: .file)
    }
}

/// Windows ↔ iPhone 局域网极速互传引擎（纯 Network.framework 流式 TCP/HTTP，支持大文件直写磁盘）。
@MainActor
final class LANTransferEngine: ObservableObject {
    @Published private(set) var isRunning = false
    @Published private(set) var serverURLString = ""
    @Published private(set) var portNumber: UInt16 = 8080
    @Published private(set) var files: [TransferFileItem] = []
    @Published private(set) var recentTexts: [String] = []
    @Published var errorMessage: String?
    @Published var statusNotice: String?

    var onReceiveText: ((String) -> Void)?

    let storageDirectory: URL = {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let dir = docs.appendingPathComponent("HaloTransfer", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }()

    private var listener: NWListener?
    private let serverQueue = DispatchQueue(label: "com.storeswitch.lantransfer.server", qos: .userInitiated)
    private var activeHandlers: [ObjectIdentifier: LANConnectionHandler] = [:]

    func start() {
        guard listener == nil else {
            refreshFiles()
            return
        }
        errorMessage = nil
        refreshFiles()
        startListener(preferredPort: 8080, allowFallback: true)
    }

    func stop() {
        listener?.cancel()
        listener = nil
        let handlers = Array(activeHandlers.values)
        activeHandlers.removeAll()
        for h in handlers {
            h.cancel()
        }
        isRunning = false
        serverURLString = ""
    }

    func refreshFiles() {
        let dir = storageDirectory
        let keys: Set<URLResourceKey> = [.fileSizeKey, .contentModificationDateKey, .isRegularFileKey]
        let urls = (try? FileManager.default.contentsOfDirectory(
            at: dir,
            includingPropertiesForKeys: Array(keys),
            options: [.skipsHiddenFiles]
        )) ?? []

        let mapped: [TransferFileItem] = urls.compactMap { url in
            guard let values = try? url.resourceValues(forKeys: keys),
                  values.isRegularFile == true else { return nil }
            return TransferFileItem(
                name: url.lastPathComponent,
                url: url,
                sizeBytes: Int64(values.fileSize ?? 0),
                modifiedDate: values.contentModificationDate ?? Date.distantPast
            )
        }
        files = mapped.sorted { $0.modifiedDate > $1.modifiedDate }
    }

    func importSecurityScopedFile(_ sourceURL: URL) {
        let accessed = sourceURL.startAccessingSecurityScopedResource()
        defer { if accessed { sourceURL.stopAccessingSecurityScopedResource() } }

        let targetURL = Self.uniqueDestinationURL(in: storageDirectory, rawName: sourceURL.lastPathComponent)
        do {
            try FileManager.default.copyItem(at: sourceURL, to: targetURL)
            refreshFiles()
            showNotice("已添加 \(targetURL.lastPathComponent)")
        } catch {
            errorMessage = "导入失败：\(error.localizedDescription)"
        }
    }

    func importCopiedFile(from tempURL: URL, preferredName: String) {
        let targetURL = Self.uniqueDestinationURL(in: storageDirectory, rawName: preferredName)
        do {
            try FileManager.default.copyItem(at: tempURL, to: targetURL)
            refreshFiles()
            showNotice("已添加 \(targetURL.lastPathComponent)")
        } catch {
            errorMessage = "导入失败：\(error.localizedDescription)"
        }
    }

    func importData(_ data: Data, preferredName: String) {
        let targetURL = Self.uniqueDestinationURL(in: storageDirectory, rawName: preferredName)
        do {
            try data.write(to: targetURL, options: .atomic)
            refreshFiles()
            showNotice("已添加 \(targetURL.lastPathComponent)")
        } catch {
            errorMessage = "保存失败：\(error.localizedDescription)"
        }
    }

    func deleteFile(_ item: TransferFileItem) {
        try? FileManager.default.removeItem(at: item.url)
        refreshFiles()
    }

    func clearAllFiles() {
        for item in files {
            try? FileManager.default.removeItem(at: item.url)
        }
        refreshFiles()
    }

    static func makeQRCode(from string: String) -> UIImage? {
        guard !string.isEmpty, let data = string.data(using: .utf8) else { return nil }
        let filter = CIFilter.qrCodeGenerator()
        filter.message = data
        filter.correctionLevel = "M"
        guard let output = filter.outputImage else { return nil }
        let scaled = output.transformed(by: CGAffineTransform(scaleX: 10, y: 10))
        let context = CIContext()
        guard let cgImage = context.createCGImage(scaled, from: scaled.extent) else { return nil }
        return UIImage(cgImage: cgImage)
    }

    // MARK: - Private Listener

    private func startListener(preferredPort: UInt16?, allowFallback: Bool) {
        do {
            let params = NWParameters.tcp
            params.allowLocalEndpointReuse = true
            let nwPort: NWEndpoint.Port = preferredPort.flatMap { NWEndpoint.Port(rawValue: $0) } ?? .any
            let newListener = try NWListener(using: params, on: nwPort)

            newListener.stateUpdateHandler = { [weak self] state in
                Task { @MainActor [weak self] in
                    guard let self else { return }
                    switch state {
                    case .ready:
                        let actualPort = newListener.port?.rawValue ?? preferredPort ?? 8080
                        self.portNumber = actualPort
                        let ip = Self.wifiIPv4() ?? "127.0.0.1"
                        self.serverURLString = "http://\(ip):\(actualPort)"
                        self.isRunning = true
                        self.errorMessage = nil
                    case .failed(let err):
                        self.listener?.cancel()
                        self.listener = nil
                        if allowFallback && preferredPort != nil {
                            self.startListener(preferredPort: nil, allowFallback: false)
                        } else {
                            self.isRunning = false
                            self.errorMessage = "服务启动失败：\(err.localizedDescription)"
                        }
                    case .cancelled:
                        self.isRunning = false
                    default:
                        break
                    }
                }
            }

            newListener.newConnectionHandler = { [weak self] connection in
                Task { @MainActor [weak self] in
                    self?.acceptConnection(connection)
                }
            }

            listener = newListener
            newListener.start(queue: serverQueue)
        } catch {
            if allowFallback && preferredPort != nil {
                startListener(preferredPort: nil, allowFallback: false)
            } else {
                errorMessage = "无法监听端口：\(error.localizedDescription)"
            }
        }
    }

    private func acceptConnection(_ connection: NWConnection) {
        let handler = LANConnectionHandler(
            connection: connection,
            storageDirectory: storageDirectory,
            queue: serverQueue,
            onFileUploaded: { [weak self] name in
                Task { @MainActor [weak self] in
                    self?.refreshFiles()
                    self?.showNotice("收到文件 \(name)")
                }
            },
            onTextReceived: { [weak self] text in
                Task { @MainActor [weak self] in
                    guard let self else { return }
                    if !self.recentTexts.contains(text) {
                        self.recentTexts.insert(text, at: 0)
                        if self.recentTexts.count > 20 { self.recentTexts.removeLast() }
                    }
                    self.onReceiveText?(text)
                    self.showNotice("已接收电脑文本并同步剪贴板")
                }
            },
            onFinished: { [weak self] key in
                Task { @MainActor [weak self] in
                    self?.activeHandlers.removeValue(forKey: key)
                }
            }
        )
        activeHandlers[ObjectIdentifier(handler)] = handler
        handler.start()
    }

    private func showNotice(_ text: String) {
        withAnimation(OrbitMotion.morph) { statusNotice = text }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) { [weak self] in
            withAnimation(OrbitMotion.exit) {
                if self?.statusNotice == text {
                    self?.statusNotice = nil
                }
            }
        }
    }

    nonisolated static func uniqueDestinationURL(in directory: URL, rawName: String) -> URL {
        let baseRaw = (rawName as NSString).lastPathComponent
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "\\", with: "_")
        let cleaned = (baseRaw.isEmpty || baseRaw == "." || baseRaw == "..") ? "file_\(Int(Date().timeIntervalSince1970))" : baseRaw

        let ext = (cleaned as NSString).pathExtension
        let stem = (cleaned as NSString).deletingPathExtension

        var candidate = directory.appendingPathComponent(cleaned)
        var counter = 1
        while FileManager.default.fileExists(atPath: candidate.path) {
            let nextName = ext.isEmpty ? "\(stem)_\(counter)" : "\(stem)_\(counter).\(ext)"
            candidate = directory.appendingPathComponent(nextName)
            counter += 1
        }
        return candidate
    }

    private static func wifiIPv4() -> String? {
        var ifaddr: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&ifaddr) == 0, let first = ifaddr else { return nil }
        defer { freeifaddrs(ifaddr) }

        var fallbackIP: String?
        var ptr: UnsafeMutablePointer<ifaddrs>? = first
        while let cur = ptr {
            let flags = Int32(cur.pointee.ifa_flags)
            let isUp = (flags & IFF_UP) != 0
            let isLoopback = (flags & IFF_LOOPBACK) != 0
            if isUp && !isLoopback,
               let addr = cur.pointee.ifa_addr,
               addr.pointee.sa_family == UInt8(AF_INET) {
                let name = String(cString: cur.pointee.ifa_name)
                var host = [CChar](repeating: 0, count: Int(NI_MAXHOST))
                if getnameinfo(addr, socklen_t(addr.pointee.sa_len),
                               &host, socklen_t(host.count),
                               nil, 0, NI_NUMERICHOST) == 0 {
                    let ip = String(cString: host)
                    if name == "en0" { return ip }
                    if !name.hasPrefix("pdp_ip") && fallbackIP == nil {
                        fallbackIP = ip
                    }
                }
            }
            ptr = cur.pointee.ifa_next
        }
        return fallbackIP
    }
}

// MARK: - 单连接流式 HTTP/1.1 处理器（运行在 serverQueue）

private final class LANConnectionHandler {
    private let connection: NWConnection
    private let storageDirectory: URL
    private let queue: DispatchQueue
    private let onFileUploaded: (String) -> Void
    private let onTextReceived: (String) -> Void
    private let onFinished: (ObjectIdentifier) -> Void

    private var headerBuffer = Data()
    private var parsedHeader = false
    private var method = ""
    private var rawTarget = ""
    private var expectedBodyLength = 0
    private var receivedBodyLength = 0

    // 上传文件流状态
    private var uploadURL: URL?
    private var uploadHandle: FileHandle?
    private var textBuffer = Data()
    private var isTextUpload = false
    private var closed = false

    init(connection: NWConnection,
         storageDirectory: URL,
         queue: DispatchQueue,
         onFileUploaded: @escaping (String) -> Void,
         onTextReceived: @escaping (String) -> Void,
         onFinished: @escaping (ObjectIdentifier) -> Void) {
        self.connection = connection
        self.storageDirectory = storageDirectory
        self.queue = queue
        self.onFileUploaded = onFileUploaded
        self.onTextReceived = onTextReceived
        self.onFinished = onFinished
    }

    func start() {
        connection.stateUpdateHandler = { [weak self] state in
            if case .failed = state {
                self?.cleanupAndFinish()
            } else if case .cancelled = state {
                self?.cleanupAndFinish()
            }
        }
        connection.start(queue: queue)
        receiveNextChunk()
    }

    func cancel() {
        cleanupAndFinish()
    }

    private func receiveNextChunk() {
        guard !closed else { return }
        connection.receive(minimumIncompleteLength: 1, maximumLength: 262_144) { [weak self] data, _, isComplete, error in
            guard let self, !self.closed else { return }
            if let data, !data.isEmpty {
                self.processIncomingData(data)
            }
            if error != nil || (isComplete && !self.parsedHeader) {
                self.cleanupAndFinish()
            } else if isComplete && self.parsedHeader && self.receivedBodyLength < self.expectedBodyLength {
                self.sendResponse(status: "400 Bad Request", contentType: "text/plain; charset=utf-8", body: Data("Incomplete upload".utf8))
            } else if !self.closed && (!self.parsedHeader || self.receivedBodyLength < self.expectedBodyLength) {
                self.receiveNextChunk()
            }
        }
    }

    private func processIncomingData(_ chunk: Data) {
        if !parsedHeader {
            headerBuffer.append(chunk)
            let delimiter = Data("\r\n\r\n".utf8)
            guard let range = headerBuffer.range(of: delimiter) else {
                if headerBuffer.count > 65_536 {
                    sendResponse(status: "431 Request Header Fields Too Large", contentType: "text/plain", body: Data())
                }
                return
            }

            let headerData = headerBuffer.subdata(in: 0..<range.lowerBound)
            let leftoverBody = headerBuffer.subdata(in: range.upperBound..<headerBuffer.count)
            headerBuffer.removeAll(keepingCapacity: false)

            guard let headerString = String(data: headerData, encoding: .utf8) else {
                sendResponse(status: "400 Bad Request", contentType: "text/plain", body: Data())
                return
            }

            let lines = headerString.components(separatedBy: "\r\n")
            guard let requestLine = lines.first else {
                sendResponse(status: "400 Bad Request", contentType: "text/plain", body: Data())
                return
            }
            let parts = requestLine.split(separator: " ", maxSplits: 2)
            guard parts.count >= 2 else {
                sendResponse(status: "400 Bad Request", contentType: "text/plain", body: Data())
                return
            }

            method = String(parts[0]).uppercased()
            rawTarget = String(parts[1])
            parsedHeader = true

            for line in lines.dropFirst() {
                if let colon = line.firstIndex(of: ":") {
                    let key = line[..<colon].trimmingCharacters(in: .whitespaces).lowercased()
                    let val = line[line.index(after: colon)...].trimmingCharacters(in: .whitespaces)
                    if key == "content-length", let len = Int(val), len >= 0 {
                        expectedBodyLength = len
                    }
                }
            }

            beginRoute(initialBody: leftoverBody)
        } else {
            appendBodyChunk(chunk)
        }
    }

    private func beginRoute(initialBody: Data) {
        let components = URLComponents(string: "http://localhost" + rawTarget)
        let path = components?.path ?? "/"

        if method == "GET" && path == "/" {
            sendResponse(status: "200 OK", contentType: "text/html; charset=utf-8", body: Data(Self.webHTML.utf8))
            return
        }

        if method == "GET" && path == "/api/files" {
            let json = buildFileListJSON()
            sendResponse(status: "200 OK", contentType: "application/json; charset=utf-8", body: json)
            return
        }

        if method == "GET" && path.hasPrefix("/files/") {
            let rawName = String(path.dropFirst("/files/".count))
            let decoded = rawName.removingPercentEncoding ?? rawName
            let safeName = (decoded as NSString).lastPathComponent
            let fileURL = storageDirectory.appendingPathComponent(safeName)
            guard !safeName.isEmpty,
                  safeName != ".",
                  safeName != "..",
                  FileManager.default.fileExists(atPath: fileURL.path) else {
                sendResponse(status: "404 Not Found", contentType: "text/plain; charset=utf-8", body: Data("File not found".utf8))
                return
            }
            streamFileResponse(at: fileURL, downloadName: safeName)
            return
        }

        if method == "POST" && path == "/upload" {
            let nameParam = components?.queryItems?.first(where: { $0.name == "name" })?.value ?? "upload.bin"
            let target = LANTransferEngine.uniqueDestinationURL(in: storageDirectory, rawName: nameParam)
            FileManager.default.createFile(atPath: target.path, contents: nil)
            guard let handle = try? FileHandle(forWritingTo: target) else {
                sendResponse(status: "500 Internal Server Error", contentType: "text/plain", body: Data("Disk error".utf8))
                return
            }
            uploadURL = target
            uploadHandle = handle
            isTextUpload = false
            appendBodyChunk(initialBody)
            return
        }

        if method == "POST" && path == "/api/text" {
            if expectedBodyLength > 1_048_576 {
                sendResponse(status: "413 Payload Too Large", contentType: "text/plain", body: Data())
                return
            }
            isTextUpload = true
            textBuffer = Data()
            appendBodyChunk(initialBody)
            return
        }

        sendResponse(status: "404 Not Found", contentType: "text/plain; charset=utf-8", body: Data("Not Found".utf8))
    }

    private func appendBodyChunk(_ chunk: Data) {
        let remaining = expectedBodyLength - receivedBodyLength
        guard remaining > 0 else {
            finishBody()
            return
        }
        let slice = chunk.count > remaining ? chunk.prefix(remaining) : chunk[...]
        receivedBodyLength += slice.count

        if isTextUpload {
            textBuffer.append(contentsOf: slice)
        } else if let handle = uploadHandle {
            do {
                try handle.write(contentsOf: slice)
            } catch {
                sendResponse(status: "500 Internal Server Error", contentType: "text/plain", body: Data("Write failed".utf8))
                return
            }
        }

        if receivedBodyLength >= expectedBodyLength {
            finishBody()
        }
    }

    private func finishBody() {
        if isTextUpload {
            let text = String(data: textBuffer, encoding: .utf8)?
                .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            textBuffer.removeAll(keepingCapacity: false)
            if !text.isEmpty {
                onTextReceived(text)
            }
            sendResponse(status: "200 OK", contentType: "application/json; charset=utf-8", body: Data("{\"ok\":true}".utf8))
        } else {
            try? uploadHandle?.close()
            uploadHandle = nil
            let uploadedName = uploadURL?.lastPathComponent ?? "file"
            uploadURL = nil
            onFileUploaded(uploadedName)
            sendResponse(status: "200 OK", contentType: "application/json; charset=utf-8", body: Data("{\"ok\":true}".utf8))
        }
    }

    private func buildFileListJSON() -> Data {
        let keys: Set<URLResourceKey> = [.fileSizeKey, .contentModificationDateKey, .isRegularFileKey]
        let urls = (try? FileManager.default.contentsOfDirectory(
            at: storageDirectory,
            includingPropertiesForKeys: Array(keys),
            options: [.skipsHiddenFiles]
        )) ?? []

        struct FileDTO: Encodable {
            let name: String
            let size: Int64
            let sizeText: String
        }

        let dtos: [FileDTO] = urls.compactMap { url in
            guard let vals = try? url.resourceValues(forKeys: keys),
                  vals.isRegularFile == true else { return nil }
            let sz = Int64(vals.fileSize ?? 0)
            return FileDTO(
                name: url.lastPathComponent,
                size: sz,
                sizeText: ByteCountFormatter.string(fromByteCount: sz, countStyle: .file)
            )
        }.sorted { $0.name < $1.name }

        return (try? JSONEncoder().encode(dtos)) ?? Data("[]".utf8)
    }

    private func streamFileResponse(at fileURL: URL, downloadName: String) {
        guard let attrs = try? FileManager.default.attributesOfItem(atPath: fileURL.path),
              let sizeNum = attrs[.size] as? NSNumber,
              let handle = try? FileHandle(forReadingFrom: fileURL) else {
            sendResponse(status: "500 Internal Server Error", contentType: "text/plain", body: Data("Read error".utf8))
            return
        }

        let totalSize = sizeNum.int64Value
        let encodedName = downloadName.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? "download"
        let header = "HTTP/1.1 200 OK\r\n" +
            "Content-Type: application/octet-stream\r\n" +
            "Content-Length: \(totalSize)\r\n" +
            "Content-Disposition: attachment; filename=\"\(encodedName)\"; filename*=UTF-8''\(encodedName)\r\n" +
            "Connection: close\r\n\r\n"

        connection.send(content: Data(header.utf8), completion: .contentProcessed { [weak self] err in
            guard let self else {
                try? handle.close()
                return
            }
            if err != nil {
                try? handle.close()
                self.cleanupAndFinish()
                return
            }
            self.sendNextFileChunk(handle: handle)
        })
    }

    private func sendNextFileChunk(handle: FileHandle) {
        guard !closed else {
            try? handle.close()
            return
        }
        let data = (try? handle.read(upToCount: 262_144)) ?? Data()
        if data.isEmpty {
            try? handle.close()
            cleanupAndFinish()
            return
        }
        connection.send(content: data, completion: .contentProcessed { [weak self] err in
            guard let self else {
                try? handle.close()
                return
            }
            if err != nil {
                try? handle.close()
                self.cleanupAndFinish()
            } else {
                self.sendNextFileChunk(handle: handle)
            }
        })
    }

    private func sendResponse(status: String, contentType: String, body: Data) {
        let header = "HTTP/1.1 \(status)\r\n" +
            "Content-Type: \(contentType)\r\n" +
            "Content-Length: \(body.count)\r\n" +
            "Cache-Control: no-store\r\n" +
            "Connection: close\r\n\r\n"
        var packet = Data(header.utf8)
        packet.append(body)
        connection.send(content: packet, completion: .contentProcessed { [weak self] _ in
            self?.cleanupAndFinish()
        })
    }

    private func cleanupAndFinish() {
        guard !closed else { return }
        closed = true
        try? uploadHandle?.close()
        uploadHandle = nil
        if let uploadURL {
            // 若上传未完成而断开，清理残余半成品文件
            if receivedBodyLength < expectedBodyLength {
                try? FileManager.default.removeItem(at: uploadURL)
            }
            self.uploadURL = nil
        }
        connection.cancel()
        onFinished(ObjectIdentifier(self))
    }

    // 响应式 HTML5 网页端（Windows / macOS 浏览器直接拖放互传 .ipa、视频与文本）
    private static let webHTML = """
    <!doctype html>
    <html lang="zh-CN">
    <head>
      <meta charset="utf-8" />
      <meta name="viewport" content="width=device-width,initial-scale=1" />
      <title>Halo AirBridge · 局域网快传</title>
      <style>
        :root { --bg:#f5f7fb; --card:#ffffffd9; --ink:#171b26; --muted:#566072; --blue:#2563eb; --line:#e2e7f0; }
        * { box-sizing:border-box; }
        body { margin:0; font-family:-apple-system,BlinkMacSystemFont,"Segoe UI",sans-serif; background:radial-gradient(circle at top right,#e6eeff,var(--bg) 55%); color:var(--ink); min-height:100vh; padding:28px 16px; }
        .wrap { max-width:760px; margin:0 auto; display:grid; gap:18px; }
        .card { background:var(--card); backdrop-filter:blur(18px); border:1px solid #fff; box-shadow:0 12px 32px rgba(23,27,38,.06); border-radius:22px; padding:20px; }
        .eyebrow { font-size:11px; font-weight:700; letter-spacing:1.6px; color:var(--blue); text-transform:uppercase; }
        h1 { margin:4px 0 6px; font-size:28px; letter-spacing:-.6px; }
        .sub { color:var(--muted); font-size:13.5px; margin:0; }
        .drop { border:2px dashed #b9c8ef; border-radius:18px; padding:28px 16px; text-align:center; background:#f8faff; cursor:pointer; transition:.2s; }
        .drop.over { border-color:var(--blue); background:#e6eeff; }
        .btn { display:inline-flex; align-items:center; justify-content:center; gap:6px; background:var(--blue); color:#fff; border:0; border-radius:999px; padding:10px 18px; font-size:14px; font-weight:600; cursor:pointer; text-decoration:none; }
        .btn.ghost { background:#e6eeff; color:var(--blue); }
        textarea { width:100%; min-height:76px; border:1px solid var(--line); border-radius:14px; padding:12px; font-size:14px; resize:vertical; font-family:inherit; outline:none; }
        textarea:focus { border-color:var(--blue); }
        .row { display:flex; align-items:center; justify-content:space-between; gap:12px; padding:12px 14px; background:#fff; border:1px solid var(--line); border-radius:14px; margin-top:10px; }
        .name { font-weight:600; font-size:14px; word-break:break-all; }
        .meta { color:var(--muted); font-size:12px; margin-top:2px; }
        .bar { height:6px; background:#e2e8f3; border-radius:99px; overflow:hidden; margin-top:10px; display:none; }
        .bar > div { height:100%; width:0; background:var(--blue); transition:width .1s; }
        .toast { font-size:13px; color:var(--blue); font-weight:600; margin-top:8px; min-height:18px; }
      </style>
    </head>
    <body>
      <div class="wrap">
        <div class="card">
          <div class="eyebrow">Halo / AirBridge</div>
          <h1>Windows ↔ iPhone 局域网快传</h1>
          <p class="sub">支持直接拖入 .ipa 安装包、视频或任意大文件，传输速度走本地满速 Wi-Fi。</p>
        </div>

        <div class="card">
          <div id="drop" class="drop">
            <div style="font-weight:700;font-size:16px;margin-bottom:6px;">拖放文件到这里，或点击选择</div>
            <div class="sub">文件将直接保存到 iPhone 的 Halo 快传列表</div>
            <input id="fileInput" type="file" multiple style="display:none" />
          </div>
          <div id="progWrap" class="bar"><div id="progBar"></div></div>
          <div id="uploadStatus" class="toast"></div>
        </div>

        <div class="card">
          <div style="font-weight:700;margin-bottom:8px;">发送文字到 iPhone 剪贴板</div>
          <textarea id="txt" placeholder="粘贴链接、账号或任意文本…"></textarea>
          <div style="margin-top:10px;display:flex;justify-content:space-between;align-items:center;">
            <span id="txtStatus" class="toast" style="margin:0"></span>
            <button class="btn" onclick="sendText()">发送到 iPhone</button>
          </div>
        </div>

        <div class="card">
          <div style="display:flex;justify-content:space-between;align-items:center;">
            <div style="font-weight:700;">iPhone 共享文件列表</div>
            <button class="btn ghost" onclick="loadFiles()">刷新</button>
          </div>
          <div id="list"></div>
        </div>
      </div>

      <script>
        const drop = document.getElementById('drop');
        const input = document.getElementById('fileInput');
        const barWrap = document.getElementById('progWrap');
        const bar = document.getElementById('progBar');
        const statusEl = document.getElementById('uploadStatus');

        drop.onclick = () => input.click();
        drop.ondragover = e => { e.preventDefault(); drop.classList.add('over'); };
        drop.ondragleave = () => drop.classList.remove('over');
        drop.ondrop = e => { e.preventDefault(); drop.classList.remove('over'); uploadQueue([...e.dataTransfer.files]); };
        input.onchange = () => { uploadQueue([...input.files]); input.value = ''; };

        async function uploadQueue(files) {
          for (const file of files) {
            await uploadOne(file);
          }
          loadFiles();
        }

        function uploadOne(file) {
          return new Promise((resolve) => {
            const xhr = new XMLHttpRequest();
            xhr.open('POST', '/upload?name=' + encodeURIComponent(file.name));
            barWrap.style.display = 'block';
            bar.style.width = '0%';
            statusEl.textContent = '正在发送：' + file.name;
            xhr.upload.onprogress = e => {
              if (e.lengthComputable) bar.style.width = Math.round(e.loaded / e.total * 100) + '%';
            };
            xhr.onload = () => {
              statusEl.textContent = xhr.status === 200 ? '发送成功：' + file.name : '发送失败：' + file.name;
              setTimeout(() => { barWrap.style.display = 'none'; }, 1000);
              resolve();
            };
            xhr.onerror = () => { statusEl.textContent = '连接中断'; resolve(); };
            xhr.send(file);
          });
        }

        async function sendText() {
          const el = document.getElementById('txt');
          const t = el.value.trim();
          if (!t) return;
          const res = await fetch('/api/text', { method: 'POST', body: t });
          if (res.ok) {
            el.value = '';
            document.getElementById('txtStatus').textContent = '已发送到 iPhone！';
            setTimeout(() => { document.getElementById('txtStatus').textContent = ''; }, 2000);
          }
        }

        async function loadFiles() {
          const res = await fetch('/api/files');
          const files = await res.json();
          const list = document.getElementById('list');
          if (!files.length) {
            list.innerHTML = '<p class="sub" style="margin-top:12px;">暂无文件，可以在电脑端拖入上传，或在 iPhone Halo 中添加文件/照片。</p>';
            return;
          }
          list.innerHTML = files.map(f => `
            <div class="row">
              <div>
                <div class="name">${escapeHtml(f.name)}</div>
                <div class="meta">${escapeHtml(f.sizeText)}</div>
              </div>
              <a class="btn ghost" href="/files/${encodeURIComponent(f.name)}" download>下载</a>
            </div>
          `).join('');
        }

        function escapeHtml(s) {
          return s.replace(/[&<>"']/g, c => ({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]));
        }

        loadFiles();
        setInterval(loadFiles, 4000);
      </script>
    </body>
    </html>
    """
}
