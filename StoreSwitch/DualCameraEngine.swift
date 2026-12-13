import AVFoundation
import CoreImage
import Metal
import Photos
import SwiftUI
import UIKit

enum DualLayoutMode: String, CaseIterable, Hashable {
    case pip
    case split

    var title: String {
        switch self {
        case .pip: return "画中画"
        case .split: return "分屏"
        }
    }
}

/// 跨线程读取的合成参数（由主线程更新，dataOutputQueue 读取）
private final class DualRenderConfig {
    private let lock = NSLock()
    private var _layoutMode: DualLayoutMode = .pip
    private var _backIsPrimary = true
    private var _pipOrigin = CGPoint(x: 0.64, y: 0.05)

    var snapshot: (layout: DualLayoutMode, backIsPrimary: Bool, pipOrigin: CGPoint) {
        lock.lock()
        defer { lock.unlock() }
        return (_layoutMode, _backIsPrimary, _pipOrigin)
    }

    func update(layoutMode: DualLayoutMode? = nil,
                backIsPrimary: Bool? = nil,
                pipOrigin: CGPoint? = nil) {
        lock.lock()
        if let layoutMode { _layoutMode = layoutMode }
        if let backIsPrimary { _backIsPrimary = backIsPrimary }
        if let pipOrigin { _pipOrigin = pipOrigin }
        lock.unlock()
    }
}

/// 纯净前后双摄引擎：基于苹果公开 AVCaptureMultiCamSession + CoreImage GPU 实时合成 + AVAssetWriter。
@MainActor
final class DualCameraEngine: NSObject, ObservableObject {
    @Published private(set) var isSupported = AVCaptureMultiCamSession.isMultiCamSupported
    @Published private(set) var permissionDenied = false
    @Published private(set) var isRunning = false
    @Published private(set) var isRecording = false
    @Published private(set) var recordingSeconds = 0
    @Published var layoutMode: DualLayoutMode = .pip {
        didSet { renderConfig.update(layoutMode: layoutMode) }
    }
    @Published private(set) var backIsPrimary = true {
        didSet { renderConfig.update(backIsPrimary: backIsPrimary) }
    }
    @Published var pipNormalizedOrigin = CGPoint(x: 0.64, y: 0.05) {
        didSet { renderConfig.update(pipOrigin: pipNormalizedOrigin) }
    }
    @Published private(set) var backPort: AVCaptureInput.Port?
    @Published private(set) var frontPort: AVCaptureInput.Port?
    @Published var errorMessage: String?
    @Published var savedNotice: String?

    let session = AVCaptureMultiCamSession()

    private let sessionQueue = DispatchQueue(label: "com.storeswitch.dualcam.session")
    private let dataOutputQueue = DispatchQueue(label: "com.storeswitch.dualcam.output", qos: .userInitiated)
    private nonisolated(unsafe) let renderConfig = DualRenderConfig()

    private var isConfigured = false
    private var backDeviceInput: AVCaptureDeviceInput?
    private var frontDeviceInput: AVCaptureDeviceInput?
    private nonisolated(unsafe) let backVideoOutput = AVCaptureVideoDataOutput()
    private nonisolated(unsafe) let frontVideoOutput = AVCaptureVideoDataOutput()
    private nonisolated(unsafe) let audioOutput = AVCaptureAudioDataOutput()
    private var recordTimer: Timer?

    // 录制与 GPU 合成状态（仅在 dataOutputQueue 上读写）
    private nonisolated(unsafe) let ciContext: CIContext = {
        if let device = MTLCreateSystemDefaultDevice() {
            return CIContext(mtlDevice: device, options: [.useSoftwareRenderer: false])
        }
        return CIContext()
    }()
    private nonisolated(unsafe) let outputSize = CGSize(width: 1080, height: 1920)
    private nonisolated(unsafe) var latestBackBuffer: CVPixelBuffer?
    private nonisolated(unsafe) var latestFrontBuffer: CVPixelBuffer?
    private nonisolated(unsafe) var recordingActive = false
    private nonisolated(unsafe) var assetWriter: AVAssetWriter?
    private nonisolated(unsafe) var videoWriterInput: AVAssetWriterInput?
    private nonisolated(unsafe) var audioWriterInput: AVAssetWriterInput?
    private nonisolated(unsafe) var pixelBufferAdaptor: AVAssetWriterInputPixelBufferAdaptor?
    private nonisolated(unsafe) var writerSessionStarted = false
    private nonisolated(unsafe) var lastWrittenPTS: CMTime = .invalid
    private nonisolated(unsafe) var activeRecordingURL: URL?

    var primaryPort: AVCaptureInput.Port? { backIsPrimary ? backPort : frontPort }
    var secondaryPort: AVCaptureInput.Port? { backIsPrimary ? frontPort : backPort }
    var primaryIsMirrored: Bool { !backIsPrimary }
    var secondaryIsMirrored: Bool { backIsPrimary }

    func start() {
        errorMessage = nil
        guard AVCaptureMultiCamSession.isMultiCamSupported else {
            isSupported = false
            return
        }
        isSupported = true

        Task {
            let granted = await ensurePermissions()
            guard granted else {
                permissionDenied = true
                return
            }
            permissionDenied = false
            configureAndRun()
        }
    }

    func stop() {
        if isRecording {
            stopRecording()
        }
        sessionQueue.async { [weak self] in
            guard let self else { return }
            if self.session.isRunning {
                self.session.stopRunning()
            }
            Task { @MainActor [weak self] in
                self?.isRunning = false
            }
        }
    }

    func swapCameras() {
        withAnimation(OrbitMotion.slide) {
            backIsPrimary.toggle()
        }
    }

    func toggleRecording() {
        if isRecording {
            stopRecording()
        } else {
            startRecording()
        }
    }

    /// 串行化更新预览层与输入端口之间的连接
    func bindPreview(_ previewLayer: AVCaptureVideoPreviewLayer,
                     previousConnection: AVCaptureConnection?,
                     port: AVCaptureInput.Port?,
                     mirrored: Bool,
                     completion: @escaping (AVCaptureConnection?) -> Void) {
        sessionQueue.async { [weak self] in
            guard let self else { return }
            self.session.beginConfiguration()
            if let previousConnection {
                self.session.removeConnection(previousConnection)
            }
            var newConnection: AVCaptureConnection?
            if let port {
                let connection = AVCaptureConnection(inputPort: port, videoPreviewLayer: previewLayer)
                if self.session.canAddConnection(connection) {
                    self.session.addConnection(connection)
                    if connection.isVideoRotationAngleSupported(90) {
                        connection.videoRotationAngle = 90
                    }
                    if connection.isVideoMirroringSupported {
                        connection.automaticallyAdjustsVideoMirroring = false
                        connection.isVideoMirrored = mirrored
                    }
                    newConnection = connection
                }
            }
            self.session.commitConfiguration()
            DispatchQueue.main.async {
                completion(newConnection)
            }
        }
    }

    // MARK: - 权限与会话配置

    private func ensurePermissions() async -> Bool {
        let videoOK = await requestAccess(for: .video)
        let audioOK = await requestAccess(for: .audio)
        return videoOK && audioOK
    }

    private func requestAccess(for mediaType: AVMediaType) async -> Bool {
        switch AVCaptureDevice.authorizationStatus(for: mediaType) {
        case .authorized:
            return true
        case .notDetermined:
            return await AVCaptureDevice.requestAccess(for: mediaType)
        default:
            return false
        }
    }

    private func configureAndRun() {
        sessionQueue.async { [weak self] in
            guard let self else { return }
            do {
                try? AVAudioSession.sharedInstance().setCategory(
                    .playAndRecord,
                    mode: .videoRecording,
                    options: [.defaultToSpeaker]
                )
                try? AVAudioSession.sharedInstance().setActive(true)

                if !self.isConfigured {
                    try self.configureSession()
                    self.isConfigured = true
                }
                if !self.session.isRunning {
                    self.session.startRunning()
                }
                let running = self.session.isRunning
                Task { @MainActor [weak self] in
                    self?.isRunning = running
                }
            } catch {
                let message = error.localizedDescription
                Task { @MainActor [weak self] in
                    self?.errorMessage = "双摄启动失败：\(message)"
                    self?.isRunning = false
                }
            }
        }
    }

    private func configureSession() throws {
        session.beginConfiguration()
        defer { session.commitConfiguration() }

        guard let backCamera = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back),
              let frontCamera = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .front) else {
            throw NSError(domain: "DualCamera", code: -1,
                          userInfo: [NSLocalizedDescriptionKey: "未检测到前后广角摄像头"])
        }

        let backInput = try AVCaptureDeviceInput(device: backCamera)
        let frontInput = try AVCaptureDeviceInput(device: frontCamera)

        guard session.canAddInput(backInput), session.canAddInput(frontInput) else {
            throw NSError(domain: "DualCamera", code: -2,
                          userInfo: [NSLocalizedDescriptionKey: "无法同时接入前后摄像头"])
        }
        session.addInputWithNoConnections(backInput)
        session.addInputWithNoConnections(frontInput)
        backDeviceInput = backInput
        frontDeviceInput = frontInput

        // 优先选择 1080p 30fps 多摄兼容格式；若硬件带宽紧张则自动降为 720p
        selectMultiCamFormat(for: backCamera, preferredWidth: 1920)
        selectMultiCamFormat(for: frontCamera, preferredWidth: 1920)

        guard let backPort = backInput.ports(
                for: .video, sourceDeviceType: backCamera.deviceType, sourceDevicePosition: .back).first,
              let frontPort = frontInput.ports(
                for: .video, sourceDeviceType: frontCamera.deviceType, sourceDevicePosition: .front).first else {
            throw NSError(domain: "DualCamera", code: -3,
                          userInfo: [NSLocalizedDescriptionKey: "无法获取摄像头视频端口"])
        }

        configureVideoOutput(backVideoOutput, port: backPort, mirrored: false)
        configureVideoOutput(frontVideoOutput, port: frontPort, mirrored: true)

        if session.hardwareCost > 1.0 {
            selectMultiCamFormat(for: backCamera, preferredWidth: 1280)
            selectMultiCamFormat(for: frontCamera, preferredWidth: 1280)
        }

        // 音频输入输出
        if let mic = AVCaptureDevice.default(for: .audio),
           let micInput = try? AVCaptureDeviceInput(device: mic),
           session.canAddInput(micInput),
           let audioPort = micInput.ports.first {
            session.addInputWithNoConnections(micInput)
            if session.canAddOutput(audioOutput) {
                session.addOutputWithNoConnections(audioOutput)
                audioOutput.setSampleBufferDelegate(self, queue: dataOutputQueue)
                let audioConn = AVCaptureConnection(inputPorts: [audioPort], output: audioOutput)
                if session.canAddConnection(audioConn) {
                    session.addConnection(audioConn)
                }
            }
        }

        Task { @MainActor [weak self] in
            self?.backPort = backPort
            self?.frontPort = frontPort
        }
    }

    private func configureVideoOutput(_ output: AVCaptureVideoDataOutput,
                                      port: AVCaptureInput.Port,
                                      mirrored: Bool) {
        output.alwaysDiscardsVideoFrames = true
        output.videoSettings = [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA
        ]
        output.setSampleBufferDelegate(self, queue: dataOutputQueue)
        if session.canAddOutput(output) {
            session.addOutputWithNoConnections(output)
            let conn = AVCaptureConnection(inputPorts: [port], output: output)
            if session.canAddConnection(conn) {
                session.addConnection(conn)
                if conn.isVideoRotationAngleSupported(90) {
                    conn.videoRotationAngle = 90
                }
                if conn.isVideoMirroringSupported {
                    conn.automaticallyAdjustsVideoMirroring = false
                    conn.isVideoMirrored = mirrored
                }
            }
        }
    }

    private func selectMultiCamFormat(for device: AVCaptureDevice, preferredWidth: Int32) {
        let supported = device.formats.filter { format in
            guard format.isMultiCamSupported else { return false }
            let dims = CMVideoFormatDescriptionGetDimensions(format.formatDescription)
            let has30fps = format.videoSupportedFrameRateRanges.contains { $0.maxFrameRate >= 29.9 }
            return dims.width <= preferredWidth && dims.width >= 960 && has30fps
        }
        guard let best = supported.max(by: { a, b in
            let da = CMVideoFormatDescriptionGetDimensions(a.formatDescription)
            let db = CMVideoFormatDescriptionGetDimensions(b.formatDescription)
            return (da.width * da.height) < (db.width * db.height)
        }) else { return }

        do {
            try device.lockForConfiguration()
            device.activeFormat = best
            let duration = CMTime(value: 1, timescale: 30)
            device.activeVideoMinFrameDuration = duration
            device.activeVideoMaxFrameDuration = duration
            device.unlockForConfiguration()
        } catch {
            // 保留默认格式
        }
    }

    // MARK: - 录制控制

    private func startRecording() {
        guard isRunning, !isRecording else { return }
        errorMessage = nil
        savedNotice = nil

        let fileURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("HaloDual_\(UUID().uuidString).mov")

        dataOutputQueue.async { [weak self] in
            guard let self else { return }
            do {
                let writer = try AVAssetWriter(outputURL: fileURL, fileType: .mov)
                let videoSettings: [String: Any] = [
                    AVVideoCodecKey: AVVideoCodecType.h264,
                    AVVideoWidthKey: Int(self.outputSize.width),
                    AVVideoHeightKey: Int(self.outputSize.height),
                    AVVideoCompressionPropertiesKey: [
                        AVVideoAverageBitRateKey: 8_000_000,
                        AVVideoExpectedSourceFrameRateKey: 30,
                        AVVideoProfileLevelKey: AVVideoProfileLevelH264HighAutoLevel
                    ]
                ]
                let vInput = AVAssetWriterInput(mediaType: .video, outputSettings: videoSettings)
                vInput.expectsMediaDataInRealTime = true

                let bufferAttrs: [String: Any] = [
                    kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
                    kCVPixelBufferWidthKey as String: Int(self.outputSize.width),
                    kCVPixelBufferHeightKey as String: Int(self.outputSize.height),
                    kCVPixelBufferMetalCompatibilityKey as String: true
                ]
                let adaptor = AVAssetWriterInputPixelBufferAdaptor(
                    assetWriterInput: vInput,
                    sourcePixelBufferAttributes: bufferAttrs
                )

                let audioSettings: [String: Any] = [
                    AVFormatIDKey: kAudioFormatMPEG4AAC,
                    AVNumberOfChannelsKey: 1,
                    AVSampleRateKey: 44_100,
                    AVEncoderBitRateKey: 128_000
                ]
                let aInput = AVAssetWriterInput(mediaType: .audio, outputSettings: audioSettings)
                aInput.expectsMediaDataInRealTime = true

                guard writer.canAdd(vInput), writer.canAdd(aInput) else {
                    throw NSError(domain: "DualCamera", code: -4,
                                  userInfo: [NSLocalizedDescriptionKey: "无法初始化视频写入器"])
                }
                writer.add(vInput)
                writer.add(aInput)
                writer.startWriting()

                self.assetWriter = writer
                self.videoWriterInput = vInput
                self.audioWriterInput = aInput
                self.pixelBufferAdaptor = adaptor
                self.writerSessionStarted = false
                self.lastWrittenPTS = .invalid
                self.activeRecordingURL = fileURL
                self.recordingActive = true

                Task { @MainActor [weak self] in
                    self?.isRecording = true
                    self?.recordingSeconds = 0
                    self?.startRecordTimer()
                }
            } catch {
                let message = error.localizedDescription
                Task { @MainActor [weak self] in
                    self?.errorMessage = "无法开始录制：\(message)"
                }
            }
        }
    }

    private func stopRecording() {
        stopRecordTimer()
        isRecording = false

        dataOutputQueue.async { [weak self] in
            guard let self, self.recordingActive else { return }
            self.recordingActive = false

            guard let writer = self.assetWriter, let url = self.activeRecordingURL else { return }
            let started = self.writerSessionStarted
            self.assetWriter = nil
            self.videoWriterInput = nil
            self.audioWriterInput = nil
            self.pixelBufferAdaptor = nil
            self.writerSessionStarted = false
            self.activeRecordingURL = nil

            guard started else {
                writer.cancelWriting()
                try? FileManager.default.removeItem(at: url)
                return
            }

            writer.finishWriting { [weak self] in
                Task { @MainActor [weak self] in
                    await self?.saveVideoToPhotos(url)
                }
            }
        }
    }

    private func startRecordTimer() {
        stopRecordTimer()
        recordTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.recordingSeconds += 1
            }
        }
    }

    private func stopRecordTimer() {
        recordTimer?.invalidate()
        recordTimer = nil
    }

    private func saveVideoToPhotos(_ url: URL) async {
        defer { try? FileManager.default.removeItem(at: url) }

        let status = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
        guard status == .authorized || status == .limited else {
            errorMessage = "没有系统相册写入权限，请在设置中允许访问「照片」"
            return
        }

        do {
            try await PHPhotoLibrary.shared().performChanges {
                PHAssetChangeRequest.creationRequestForAssetFromVideo(atFileURL: url)
            }
            withAnimation(OrbitMotion.morph) {
                savedNotice = "已保存到系统相册"
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.4) { [weak self] in
                withAnimation(OrbitMotion.exit) {
                    if self?.savedNotice == "已保存到系统相册" {
                        self?.savedNotice = nil
                    }
                }
            }
        } catch {
            errorMessage = "保存失败：\(error.localizedDescription)"
        }
    }
}

// MARK: - 实时视频帧合成与音频写入

extension DualCameraEngine: AVCaptureVideoDataOutputSampleBufferDelegate,
                            AVCaptureAudioDataOutputSampleBufferDelegate {
    nonisolated func captureOutput(_ output: AVCaptureOutput,
                                   didOutput sampleBuffer: CMSampleBuffer,
                                   from connection: AVCaptureConnection) {
        if output === audioOutput {
            handleAudioSample(sampleBuffer)
            return
        }
        guard let buffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        let pts = CMSampleBufferGetPresentationTimeStamp(sampleBuffer)
        let cfg = renderConfig.snapshot

        if output === backVideoOutput {
            latestBackBuffer = buffer
            if cfg.backIsPrimary {
                renderCompositeFrame(pts: pts, config: cfg)
            }
        } else if output === frontVideoOutput {
            latestFrontBuffer = buffer
            if !cfg.backIsPrimary {
                renderCompositeFrame(pts: pts, config: cfg)
            }
        }
    }

    private nonisolated func handleAudioSample(_ sampleBuffer: CMSampleBuffer) {
        guard recordingActive,
              writerSessionStarted,
              let aInput = audioWriterInput,
              aInput.isReadyForMoreMediaData else { return }
        aInput.append(sampleBuffer)
    }

    private nonisolated func renderCompositeFrame(
        pts: CMTime,
        config: (layout: DualLayoutMode, backIsPrimary: Bool, pipOrigin: CGPoint)
    ) {
        guard recordingActive,
              let writer = assetWriter,
              let vInput = videoWriterInput,
              let adaptor = pixelBufferAdaptor,
              let pool = adaptor.pixelBufferPool else { return }

        guard let backBuf = latestBackBuffer, let frontBuf = latestFrontBuffer else { return }

        if !writerSessionStarted {
            writer.startSession(atSourceTime: pts)
            writerSessionStarted = true
        }
        guard vInput.isReadyForMoreMediaData else { return }
        if lastWrittenPTS.isValid && pts <= lastWrittenPTS { return }

        var outBufferOpt: CVPixelBuffer?
        guard CVPixelBufferPoolCreatePixelBuffer(nil, pool, &outBufferOpt) == kCVReturnSuccess,
              let outBuffer = outBufferOpt else { return }

        let primaryCI = CIImage(cvPixelBuffer: config.backIsPrimary ? backBuf : frontBuf)
        let secondaryCI = CIImage(cvPixelBuffer: config.backIsPrimary ? frontBuf : backBuf)

        let fullRect = CGRect(origin: .zero, size: outputSize)
        let composited: CIImage

        switch config.layout {
        case .pip:
            let base = aspectFill(primaryCI, into: fullRect)
            let pipWidth = outputSize.width * 0.30
            let pipHeight = pipWidth * (164.0 / 116.0)
            let pipX = min(max(config.pipOrigin.x * outputSize.width, 24), outputSize.width - pipWidth - 24)
            // SwiftUI 坐标原点在左上角，CoreImage 在左下角
            let topY = min(max(config.pipOrigin.y * outputSize.height, 24), outputSize.height - pipHeight - 24)
            let pipY = outputSize.height - topY - pipHeight
            let pipRect = CGRect(x: pipX, y: pipY, width: pipWidth, height: pipHeight)
            let pipFrame = aspectFill(secondaryCI, into: pipRect)
            composited = pipFrame.composited(over: base)

        case .split:
            let halfHeight = (outputSize.height - 4) / 2
            let topRect = CGRect(x: 0, y: halfHeight + 4, width: outputSize.width, height: halfHeight)
            let bottomRect = CGRect(x: 0, y: 0, width: outputSize.width, height: halfHeight)
            let bg = CIImage(color: .black).cropped(to: fullRect)
            let topFrame = aspectFill(secondaryCI, into: topRect)
            let bottomFrame = aspectFill(primaryCI, into: bottomRect)
            composited = topFrame.composited(over: bottomFrame.composited(over: bg))
        }

        ciContext.render(
            composited,
            to: outBuffer,
            bounds: fullRect,
            colorSpace: CGColorSpaceCreateDeviceRGB()
        )
        if adaptor.append(outBuffer, withPresentationTime: pts) {
            lastWrittenPTS = pts
        }
    }

    private nonisolated func aspectFill(_ image: CIImage, into target: CGRect) -> CIImage {
        let extent = image.extent
        guard extent.width > 0, extent.height > 0 else { return image }
        let scale = max(target.width / extent.width, target.height / extent.height)
        let scaled = image.transformed(by: CGAffineTransform(scaleX: scale, y: scale))
        let dx = target.midX - scaled.extent.midX
        let dy = target.midY - scaled.extent.midY
        return scaled.transformed(by: CGAffineTransform(translationX: dx, y: dy)).cropped(to: target)
    }
}

// MARK: - SwiftUI 预览视图（显式连接指定镜头端口）

struct MultiCamPreviewLayerView: UIViewRepresentable {
    @ObservedObject var engine: DualCameraEngine
    let port: AVCaptureInput.Port?
    let mirrored: Bool

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeUIView(context: Context) -> PreviewHostView {
        let view = PreviewHostView()
        view.previewLayer.videoGravity = .resizeAspectFill
        view.previewLayer.setSessionWithNoConnection(engine.session)
        return view
    }

    func updateUIView(_ uiView: PreviewHostView, context: Context) {
        if context.coordinator.boundPort !== port || context.coordinator.boundMirrored != mirrored {
            let oldConn = context.coordinator.connection
            context.coordinator.boundPort = port
            context.coordinator.boundMirrored = mirrored
            engine.bindPreview(
                uiView.previewLayer,
                previousConnection: oldConn,
                port: port,
                mirrored: mirrored
            ) { newConn in
                context.coordinator.connection = newConn
            }
        }
    }

    final class Coordinator {
        var boundPort: AVCaptureInput.Port?
        var boundMirrored: Bool?
        var connection: AVCaptureConnection?
    }
}

final class PreviewHostView: UIView {
    override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
    var previewLayer: AVCaptureVideoPreviewLayer { layer as! AVCaptureVideoPreviewLayer }
}
