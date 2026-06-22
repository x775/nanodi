import AVFoundation

@MainActor
@Observable
final class AudioPlayer {
    var isPlaying: Bool = false
    var currentChannel: Channel?
    var errorMessage: String?

    private var player: AVPlayer?
    private var statusObservation: NSKeyValueObservation?

    // MARK: - Playback Control

    func play(channel: Channel, streamURL: URL) {
        stop()

        if player == nil {
            player = AVPlayer()
        }

        // AVURLAsset with Icy-MetaData header tells Icecast servers
        // to include in-stream metadata (for future Now Playing support).
        let asset = AVURLAsset(
            url: streamURL,
            options: ["AVURLAssetHTTPHeaderFieldsKey": ["Icy-MetaData": "1"]]
        )
        let item = AVPlayerItem(asset: asset)
        errorMessage = nil

        // Observe the item's status to detect failures
        statusObservation?.invalidate()
        statusObservation = item.observe(\.status, options: [.new]) { [weak self] observed, _ in
            if case .failed = observed.status {
                let message = observed.error?.localizedDescription ?? "Playback failed"
                Task { @MainActor [weak self] in
                    self?.errorMessage = message
                    self?.isPlaying = false
                }
            }
        }

        player?.replaceCurrentItem(with: item)
        player?.play()

        currentChannel = channel
        isPlaying = true
    }

    func pause() {
        player?.pause()
        isPlaying = false
    }

    func resume() {
        player?.play()
        isPlaying = true
    }

    func togglePlayPause() {
        if isPlaying {
            pause()
        } else {
            resume()
        }
    }

    func stop() {
        statusObservation?.invalidate()
        statusObservation = nil
        player?.pause()
        player?.replaceCurrentItem(with: nil)
        isPlaying = false
        currentChannel = nil
        errorMessage = nil
    }
}
