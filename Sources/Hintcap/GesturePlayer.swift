import AVFoundation
import HintcapCore
import SwiftUI

/// Plays a gesture from the movie in System Settings > Trackpad, over and over.
final class GesturePlayer {
    private static let resources = URL(filePath: "/System/Library/ExtensionKit/Extensions/TrackpadExtension.appex/Contents/Resources/")
    /// The movie was made to be watched next to a description. A hint is on screen only for a few seconds.
    private static let rate: Float = 1.5

    fileprivate let player = AVQueuePlayer()
    private let looper: AVPlayerLooper

    /// Nil if the tip isn't a gesture in the movie. Apple doesn't document the movie, so it may also move or change.
    static func load(for tip: Tip, isDark: Bool) async -> GesturePlayer? {
        guard let clip = GestureClip(tip: tip.id, naturalScrolling: TrackpadSettings.isScrollingNatural) else { return nil }
        let asset = AVURLAsset(url: resources.appending(path: isDark ? "Trackpad-dark.mov" : "Trackpad.mov"))
        guard let chapters = try? await asset.loadChapterMetadataGroups(bestMatchingPreferredLanguages: ["en"]) else { return nil }
        for chapter in chapters {
            for item in chapter.items where (try? await item.load(.stringValue)) == clip.chapter {
                return GesturePlayer(asset, range: chapter.timeRange.part(clip.part))
            }
        }
        return nil
    }

    private init(_ asset: AVAsset, range: CMTimeRange) {
        looper = AVPlayerLooper(player: player, templateItem: AVPlayerItem(asset: asset), timeRange: range)
        player.isMuted = true
        player.preventsDisplaySleepDuringVideoPlayback = false
        player.defaultRate = Self.rate
    }

    func play() { player.play() }
}

private extension CMTimeRange {
    func part(_ part: ClosedRange<Double>) -> CMTimeRange {
        CMTimeRange(
            start: start + CMTimeMultiplyByFloat64(duration, multiplier: part.lowerBound),
            duration: CMTimeMultiplyByFloat64(duration, multiplier: part.upperBound - part.lowerBound))
    }
}

/// The trackpad and the fingers. The rest of the movie shows what happens on the screen.
struct GestureView: View {
    let gesture: GesturePlayer
    let height: CGFloat
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        PlayerView(player: gesture.player)
            .frame(width: height * PlayerView.trackpad.width / PlayerView.trackpad.height, height: height)
            // The fingers are dark blue, also in the dark movie. At this size they would be hard to see.
            .brightness(colorScheme == .dark ? 0.35 : 0)
    }
}

private struct PlayerView: NSViewRepresentable {
    static let movie = CGSize(width: 920, height: 282)
    /// Where the trackpad is in the movie, from the bottom left.
    static let trackpad = CGRect(x: 126, y: 64, width: 197, height: 150)

    let player: AVPlayer

    func makeNSView(context: Context) -> CroppedView { CroppedView(player) }
    func updateNSView(_ view: CroppedView, context: Context) {}

    final class CroppedView: NSView {
        private let playerLayer = AVPlayerLayer()
        private let player: AVPlayer

        init(_ player: AVPlayer) {
            self.player = player
            super.init(frame: .zero)
            wantsLayer = true
            layer?.masksToBounds = true
            // Without this the movie's transparent parts are black.
            playerLayer.pixelBufferAttributes = [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA]
            layer?.addSublayer(playerLayer)
        }

        required init?(coder: NSCoder) { nil }

        // The card is also laid out without a window, to measure it.
        override func viewDidMoveToWindow() { playerLayer.player = window == nil ? nil : player }

        override func layout() {
            super.layout()
            let scale = bounds.width / trackpad.width
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            playerLayer.frame = CGRect(
                x: -trackpad.minX * scale, y: -trackpad.minY * scale, width: movie.width * scale, height: movie.height * scale)
            CATransaction.commit()
        }
    }
}
