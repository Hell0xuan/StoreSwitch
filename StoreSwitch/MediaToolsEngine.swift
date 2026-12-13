import AVFoundation
import Foundation
import Photos
import UIKit

/// 长截图拼接 & Live Photo 提取引擎（纯本地 Photos / AVFoundation / CoreGraphics）。
enum MediaToolsEngine {
    /// 将多张图片按第一张图的宽度等比竖向拼接，支持裁掉中间图的状态栏与底部指示条重叠区域。
    static func stitchImages(_ images: [UIImage],
                             topCropRatio: CGFloat = 0.0,
                             bottomCropRatio: CGFloat = 0.0,
                             spacing: CGFloat = 0) -> UIImage? {
        guard !images.isEmpty else { return nil }
        let normalized = images.map { normalizedUpImage($0) }
        guard let first = normalized.first, first.size.width > 0 else { return nil }

        let targetWidth = first.size.width
        var preparedSlices: [UIImage] = []

        for (index, img) in normalized.enumerated() {
            let count = normalized.count
            let trimTop: CGFloat = (index > 0 && topCropRatio > 0) ? min(topCropRatio, 0.25) : 0
            let trimBottom: CGFloat = (index < count - 1 && bottomCropRatio > 0) ? min(bottomCropRatio, 0.25) : 0

            let cropped: UIImage
            if trimTop > 0 || trimBottom > 0, let cg = img.cgImage {
                let pxW = CGFloat(cg.width)
                let pxH = CGFloat(cg.height)
                let y = pxH * trimTop
                let h = max(1, pxH * (1 - trimTop - trimBottom))
                if let sub = cg.cropping(to: CGRect(x: 0, y: y, width: pxW, height: h)) {
                    cropped = UIImage(cgImage: sub, scale: img.scale, orientation: .up)
                } else {
                    cropped = img
                }
            } else {
                cropped = img
            }
            preparedSlices.append(cropped)
        }

        let drawRects: [(image: UIImage, rect: CGRect)] = {
            var list: [(UIImage, CGRect)] = []
            var yOffset: CGFloat = 0
            for (idx, slice) in preparedSlices.enumerated() {
                let ratio = targetWidth / max(1, slice.size.width)
                let drawH = slice.size.height * ratio
                list.append((slice, CGRect(x: 0, y: yOffset, width: targetWidth, height: drawH)))
                yOffset += drawH
                if idx < preparedSlices.count - 1 {
                    yOffset += spacing
                }
            }
            return list
        }()

        let totalHeight = drawRects.last.map { $0.rect.maxY } ?? 0
        guard totalHeight > 0 else { return nil }

        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        let renderer = UIGraphicsImageRenderer(
            size: CGSize(width: targetWidth, height: totalHeight),
            format: format
        )
        return renderer.image { ctx in
            UIColor.white.setFill()
            ctx.fill(CGRect(x: 0, y: 0, width: targetWidth, height: totalHeight))
            for item in drawRects {
                item.image.draw(in: item.rect)
            }
        }
    }

    private static func normalizedUpImage(_ image: UIImage) -> UIImage {
        if image.imageOrientation == .up { return image }
        let format = UIGraphicsImageRendererFormat()
        format.scale = image.scale
        return UIGraphicsImageRenderer(size: image.size, format: format).image { _ in
            image.draw(in: CGRect(origin: .zero, size: image.size))
        }
    }

    /// 从 Live Photo 的 PHAsset localIdentifier 中提取配对视频 (.mov)。
    static func extractPairedVideoURL(from assetIdentifier: String) async throws -> URL {
        let status = await PHPhotoLibrary.requestAuthorization(for: .readWrite)
        guard status == .authorized || status == .limited else {
            throw NSError(domain: "MediaTools", code: -1,
                          userInfo: [NSLocalizedDescriptionKey: "需要「照片」读取权限才能解析 Live Photo"])
        }

        let result = PHAsset.fetchAssets(withLocalIdentifiers: [assetIdentifier], options: nil)
        guard let asset = result.firstObject else {
            throw NSError(domain: "MediaTools", code: -2,
                          userInfo: [NSLocalizedDescriptionKey: "找不到所选的实况照片"])
        }

        let resources = PHAssetResource.assetResources(for: asset)
        guard let videoResource = resources.first(where: {
            $0.type == .pairedVideo || $0.type == .fullSizePairedVideo
        }) else {
            throw NSError(domain: "MediaTools", code: -3,
                          userInfo: [NSLocalizedDescriptionKey: "该照片不包含可导出的实况视频轨道"])
        }

        let outURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("HaloLive_\(UUID().uuidString).mov")
        try? FileManager.default.removeItem(at: outURL)

        let options = PHAssetResourceRequestOptions()
        options.isNetworkAccessAllowed = true

        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            PHAssetResourceManager.default().writeData(for: videoResource, toFile: outURL, options: options) { error in
                if let error {
                    continuation.resume(throwing: error)
                } else {
                    continuation.resume(returning: ())
                }
            }
        }
        return outURL
    }

    static func videoDuration(at url: URL) async -> Double {
        let asset = AVURLAsset(url: url)
        let duration = (try? await asset.load(.duration)) ?? .zero
        return max(0, CMTimeGetSeconds(duration))
    }

    static func extractFrame(from url: URL, at seconds: Double) async -> UIImage? {
        let asset = AVURLAsset(url: url)
        let generator = AVAssetImageGenerator(asset: asset)
        generator.appliesPreferredTrackTransform = true
        generator.requestedTimeToleranceBefore = .zero
        generator.requestedTimeToleranceAfter = .zero

        let time = CMTime(seconds: max(0, seconds), preferredTimescale: 600)
        return await Task.detached(priority: .userInitiated) {
            guard let cgImage = try? generator.copyCGImage(at: time, actualTime: nil) else {
                return nil
            }
            return UIImage(cgImage: cgImage)
        }.value
    }

    static func saveImageToPhotos(_ image: UIImage) async throws {
        let status = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
        guard status == .authorized || status == .limited else {
            throw NSError(domain: "MediaTools", code: -4,
                          userInfo: [NSLocalizedDescriptionKey: "没有系统相册写入权限"])
        }
        try await PHPhotoLibrary.shared().performChanges {
            PHAssetChangeRequest.creationRequestForAsset(from: image)
        }
    }

    static func saveVideoToPhotos(_ url: URL) async throws {
        let status = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
        guard status == .authorized || status == .limited else {
            throw NSError(domain: "MediaTools", code: -5,
                          userInfo: [NSLocalizedDescriptionKey: "没有系统相册写入权限"])
        }
        try await PHPhotoLibrary.shared().performChanges {
            PHAssetChangeRequest.creationRequestForAssetFromVideo(atFileURL: url)
        }
    }
}
