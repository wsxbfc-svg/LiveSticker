import Foundation
import Photos
import AVFoundation
import Vision
import ImageIO
import UniformTypeIdentifiers
import CoreImage
import CoreGraphics
import UIKit

@MainActor
final class LivePhotoProcessor: ObservableObject {
    @Published var progress: Double = 0
    private let ciContext = CIContext(options: [.useSoftwareRenderer: false])

    func createGIF(assetIdentifier: String, caption: String, style: CutoutStyle, textAtTop: Bool) async throws -> URL {
        progress = 0.02
        let status = PHPhotoLibrary.authorizationStatus(for: .readWrite)
        if status == .notDetermined {
            let newStatus = await PHPhotoLibrary.requestAuthorization(for: .readWrite)
            guard newStatus == .authorized || newStatus == .limited else { throw LiveStickerError.photoPermission }
        } else if status != .authorized && status != .limited {
            throw LiveStickerError.photoPermission
        }

        guard let asset = PHAsset.fetchAssets(withLocalIdentifiers: [assetIdentifier], options: nil).firstObject else {
            throw LiveStickerError.assetMissing
        }
        let resources = PHAssetResource.assetResources(for: asset)
        guard let pairedVideo = resources.first(where: { $0.type == .pairedVideo }) else {
            throw LiveStickerError.noPairedVideo
        }
        let videoURL = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".mov")
        try await writeResource(pairedVideo, to: videoURL)
        defer { try? FileManager.default.removeItem(at: videoURL) }

        let avAsset = AVURLAsset(url: videoURL)
        let duration = try await avAsset.load(.duration)
        let seconds = min(2.6, CMTimeGetSeconds(duration))
        guard seconds > 0 else { throw LiveStickerError.invalidVideo }

        let generator = AVAssetImageGenerator(asset: avAsset)
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = CGSize(width: 360, height: 360)
        let fps = 8
        let frameCount = max(2, Int(seconds * Double(fps)))
        let output = FileManager.default.temporaryDirectory.appendingPathComponent("LiveSticker-\(UUID().uuidString).gif")
        guard let destination = CGImageDestinationCreateWithURL(output as CFURL, UTType.gif.identifier as CFString, frameCount, nil) else {
            throw LiveStickerError.gifCreation
        }
        let loopProps = [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFLoopCount: 0]]
        CGImageDestinationSetProperties(destination, loopProps as CFDictionary)

        for index in 0..<frameCount {
            try Task.checkCancellation()
            let time = CMTime(seconds: Double(index) / Double(fps), preferredTimescale: 600)
            let frame = try generator.copyCGImage(at: time, actualTime: nil)
            let cutout = try foregroundCutout(from: frame)
            let final = renderSticker(cutout, caption: caption, style: style, textAtTop: textAtTop)
            let frameProps: [CFString: Any] = [
                kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFDelayTime: 1.0 / Double(fps)]
            ]
            CGImageDestinationAddImage(destination, final, frameProps as CFDictionary)
            progress = 0.08 + 0.88 * Double(index + 1) / Double(frameCount)
        }
        guard CGImageDestinationFinalize(destination) else { throw LiveStickerError.gifCreation }
        progress = 1
        return output
    }

    private func writeResource(_ resource: PHAssetResource, to url: URL) async throws {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            let options = PHAssetResourceRequestOptions()
            options.isNetworkAccessAllowed = true
            PHAssetResourceManager.default().writeData(for: resource, toFile: url, options: options) { error in
                if let error { continuation.resume(throwing: error) }
                else { continuation.resume() }
            }
        }
    }

    private func foregroundCutout(from image: CGImage) throws -> CGImage {
        let request = VNGenerateForegroundInstanceMaskRequest()
        let handler = VNImageRequestHandler(cgImage: image)
        try handler.perform([request])
        guard let observation = request.results?.first else { throw LiveStickerError.noSubject }
        let maskBuffer = try observation.generateMaskedImage(ofInstances: observation.allInstances, from: handler, croppedToInstancesExtent: false)
        let ciImage = CIImage(cvPixelBuffer: maskBuffer)
        guard let cgImage = ciContext.createCGImage(ciImage, from: ciImage.extent) else { throw LiveStickerError.noSubject }
        return cgImage
    }

    private func renderSticker(_ subject: CGImage, caption: String, style: CutoutStyle, textAtTop: Bool) -> CGImage {
        let width = subject.width, height = subject.height
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        let bitmapInfo = CGImageAlphaInfo.premultipliedLast.rawValue
        let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4, space: colorSpace, bitmapInfo: bitmapInfo)!
        let rect = CGRect(x: 0, y: 0, width: width, height: height)

        if style == .outlined {
            let mask = subject
            context.saveGState()
            context.setShadow(offset: .zero, blur: 5, color: UIColor.white.cgColor)
            context.draw(mask, in: rect)
            context.restoreGState()
        }
        context.draw(subject, in: rect)

        if !caption.isEmpty {
            let paragraph = NSMutableParagraphStyle()
            paragraph.alignment = .center
            let fontSize = max(18, CGFloat(width) * 0.075)
            let attributes: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: fontSize, weight: .black),
                .foregroundColor: UIColor.white,
                .strokeColor: UIColor.black,
                .strokeWidth: -4,
                .paragraphStyle: paragraph
            ]
            let text = NSAttributedString(string: caption, attributes: attributes)
            let textRect = CGRect(x: 4, y: textAtTop ? 5 : CGFloat(height) - fontSize * 2.2, width: CGFloat(width) - 8, height: fontSize * 1.8)
            UIGraphicsPushContext(context)
            text.draw(in: textRect)
            UIGraphicsPopContext()
        }
        return context.makeImage()!
    }
}

enum LiveStickerError: LocalizedError {
    case photoPermission, assetMissing, noPairedVideo, invalidVideo, gifCreation, noSubject
    var errorDescription: String? {
        switch self {
        case .photoPermission: return "请在设置中允许 LiveSticker 访问照片。"
        case .assetMissing: return "找不到所选照片。"
        case .noPairedVideo: return "这张照片没有可读取的实况视频资源。"
        case .invalidVideo: return "实况视频时长无效。"
        case .gifCreation: return "GIF 文件生成失败。"
        case .noSubject: return "没有识别到可抠出的主体，请换一张人物更清晰的照片。"
        }
    }
}

enum PhotoLibrarySaver {
    static func saveGIF(at url: URL) async throws {
        try await PHPhotoLibrary.shared().performChanges {
            let request = PHAssetCreationRequest.forAsset()
            request.addResource(with: .photo, fileURL: url, options: nil)
        }
    }
}

enum GIFFrames {
    static func frames(url: URL) -> [UIImage] {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return [] }
        return (0..<CGImageSourceGetCount(source)).compactMap { index in
            CGImageSourceCreateImageAtIndex(source, index, nil).map(UIImage.init(cgImage:))
        }
    }
}
