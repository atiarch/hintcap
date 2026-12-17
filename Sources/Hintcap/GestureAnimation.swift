import AVFoundation
import HintcapCore
import SwiftUI

/// A gesture from the movie in System Settings > Trackpad.
///
/// Decodes the few frames it needs once. Core Animation then repeats them outside of this process,
/// which takes far less work than playing the movie.
struct GestureAnimation {
    /// Where the trackpad is in the movie, from the bottom left. The rest shows what happens on the screen.
    nonisolated static let trackpad = CGRect(x: 126, y: 64, width: 197, height: 150)
    private nonisolated static let resources = URL(
        filePath: "/System/Library/ExtensionKit/Extensions/TrackpadExtension.appex/Contents/Resources/")
    /// The movie has 60 frames a second. Every third is enough for such small movements.
    private nonisolated static let frameStep = 3
    /// The movie was made to be watched next to a description. A hint is on screen only for a few seconds.
    private nonisolated static let speed = 1.5

    let frames: [CGImage]
    let duration: TimeInterval

    /// Nil if the tip isn't a gesture in the movie. Apple doesn't document the movie, so it may also move or change.
    /// - Parameter height: In pixels.
    static func load(for tip: Tip, isDark: Bool, height: CGFloat) async -> GestureAnimation? {
        guard let clip = GestureClip(tip: tip.id, naturalScrolling: TrackpadSettings.isScrollingNatural) else { return nil }
        return await load(clip, from: resources.appending(path: isDark ? "Trackpad-dark.mov" : "Trackpad.mov"), height: height)
    }

    @concurrent private static func load(_ clip: GestureClip, from movie: URL, height: CGFloat) async -> GestureAnimation? {
        let asset = AVURLAsset(url: movie)
        guard let range = await range(of: clip, in: asset), let track = try? await asset.loadTracks(withMediaType: .video).first,
              let reader = try? AVAssetReader(asset: asset) else { return nil }
        let output = AVAssetReaderTrackOutput(
            track: track, outputSettings: [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA])
        reader.timeRange = range
        let samples = reader.outputProvider(for: output)
        var frames: [CGImage] = []
        do {
            try reader.start()
            var index = 0
            while let sample = try await samples.next() {
                guard case .pixelBuffer(let buffer) = sample.content else { continue }
                if index.isMultiple(of: frameStep), let frame = buffer.withUnsafeBuffer({ trackpad(in: $0, height: height) }) { frames.append(frame) }
                index += 1
            }
        } catch {
            return nil
        }
        guard !Task.isCancelled, !frames.isEmpty else { return nil }
        return GestureAnimation(frames: frames, duration: range.duration.seconds / speed)
    }

    private nonisolated static func range(of clip: GestureClip, in asset: AVAsset) async -> CMTimeRange? {
        guard let chapters = try? await asset.loadChapterMetadataGroups(bestMatchingPreferredLanguages: ["en"]) else { return nil }
        for chapter in chapters {
            for item in chapter.items where (try? await item.load(.stringValue)) == clip.chapter {
                let (start, duration) = (chapter.timeRange.start, chapter.timeRange.duration)
                return CMTimeRange(
                    start: start + CMTimeMultiplyByFloat64(duration, multiplier: clip.part.lowerBound),
                    duration: CMTimeMultiplyByFloat64(duration, multiplier: clip.part.upperBound - clip.part.lowerBound))
            }
        }
        return nil
    }

    private nonisolated static func trackpad(in buffer: CVPixelBuffer, height: CGFloat) -> CGImage? {
        CVPixelBufferLockBaseAddress(buffer, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(buffer, .readOnly) }
        let info = CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue
        let (width, movieHeight) = (CVPixelBufferGetWidth(buffer), CVPixelBufferGetHeight(buffer))
        let scale = height / trackpad.height
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
              let movie = CGContext(
                data: CVPixelBufferGetBaseAddress(buffer), width: width, height: movieHeight, bitsPerComponent: 8,
                bytesPerRow: CVPixelBufferGetBytesPerRow(buffer), space: space, bitmapInfo: info)?.makeImage(),
              let frame = CGContext(
                data: nil, width: Int((trackpad.width * scale).rounded()), height: Int(height.rounded()), bitsPerComponent: 8,
                bytesPerRow: 0, space: space, bitmapInfo: info) else { return nil }
        frame.interpolationQuality = .high
        frame.draw(movie, in: CGRect(
            x: -trackpad.minX * scale, y: -trackpad.minY * scale, width: CGFloat(width) * scale, height: CGFloat(movieHeight) * scale))
        return frame.makeImage()
    }
}

struct GestureView: View {
    let animation: GestureAnimation
    let height: CGFloat
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        FramesView(animation: animation)
            .frame(width: height * GestureAnimation.trackpad.width / GestureAnimation.trackpad.height, height: height)
            // The fingers are dark blue, also in the dark movie. At this size they would be hard to see.
            .brightness(colorScheme == .dark ? 0.35 : 0)
    }
}

private struct FramesView: NSViewRepresentable {
    let animation: GestureAnimation

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        view.wantsLayer = true
        return view
    }

    func updateNSView(_ view: NSView, context: Context) {
        let frames = CAKeyframeAnimation(keyPath: "contents")
        frames.values = animation.frames
        frames.calculationMode = .discrete
        frames.duration = animation.duration
        frames.repeatCount = .infinity
        let rate = Float(Double(animation.frames.count) / animation.duration)
        frames.preferredFrameRateRange = CAFrameRateRange(minimum: rate / 2, maximum: rate, preferred: rate)
        view.layer?.contents = animation.frames.first
        view.layer?.add(frames, forKey: "gesture")
    }
}
