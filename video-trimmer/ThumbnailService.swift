//
//  ThumbnailService.swift
//  video-trimmer
//

import AppKit
import AVFoundation
import Foundation

final class ThumbnailService {
    func makeThumbnail(for url: URL, maxSize: CGSize = CGSize(width: 220, height: 140)) async -> NSImage? {
        let asset = AVURLAsset(url: url)
        let imageGenerator = AVAssetImageGenerator(asset: asset)
        imageGenerator.appliesPreferredTrackTransform = true
        imageGenerator.maximumSize = maxSize

        let preferredTime = CMTime(seconds: 0.5, preferredTimescale: 600)
        let cgImage: CGImage?
        if let preferredImage = await generateCGImage(at: preferredTime, using: imageGenerator) {
            cgImage = preferredImage
        } else {
            cgImage = await generateCGImage(at: .zero, using: imageGenerator)
        }

        guard let cgImage else {
            return nil
        }

        return NSImage(cgImage: cgImage, size: NSSize(width: cgImage.width, height: cgImage.height))
    }

    private func generateCGImage(at time: CMTime, using generator: AVAssetImageGenerator) async -> CGImage? {
        await withCheckedContinuation { continuation in
            generator.generateCGImagesAsynchronously(forTimes: [NSValue(time: time)]) { _, image, _, result, _ in
                guard result == .succeeded else {
                    continuation.resume(returning: nil)
                    return
                }
                continuation.resume(returning: image)
            }
        }
    }
}
