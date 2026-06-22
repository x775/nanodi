import AVFoundation
import AppKit

@MainActor
@Observable
final class AudioPlayer {
    var isPlaying: Bool = false
    var currentChannel: Channel?
    var currentTrack: TrackInfo?
    var currentArtImage: NSImage?
    var errorMessage: String?

    // now is updated every second by a timer, driving the live elapsed counter.
    var now: Date = Date()

    // MARK: - Private

    private var player: AVPlayer?
    private var statusObservation: NSKeyValueObservation?
    private var pollTask: Task<Void, Never>?
    private var timer: Timer?

    // MARK: - Computed

    /// Live elapsed time in seconds, computed from now and the track's start time.
    var elapsed: Int {
        guard let started = currentTrack?.startedAt else { return 0 }
        return max(0, Int(now.timeIntervalSince(started)))
    }

    /// Elapsed time formatted as "m:ss".
    var elapsedDisplay: String {
        let m = elapsed / 60
        let s = elapsed % 60
        return String(format: "%d:%02d", m, s)
    }

    /// Duration formatted as "m:ss".
    var durationDisplay: String {
        guard let duration = currentTrack?.duration, duration > 0 else { return "" }
        let m = duration / 60
        let s = duration % 60
        return String(format: "%d:%02d", m, s)
    }

    // MARK: - Playback Control

    func play(channel: Channel, streamURL: URL) {
        stop()

        if player == nil {
            player = AVPlayer()
        }

        let asset = AVURLAsset(
            url: streamURL,
            options: ["AVURLAssetHTTPHeaderFieldsKey": ["Icy-MetaData": "1"]]
        )
        let item = AVPlayerItem(asset: asset)
        errorMessage = nil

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

        startTimer()
        startPolling(channelId: channel.id)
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
        stopPolling()
        stopTimer()
        statusObservation?.invalidate()
        statusObservation = nil
        player?.pause()
        player?.replaceCurrentItem(with: nil)
        isPlaying = false
        currentChannel = nil
        currentTrack = nil
        currentArtImage = nil
        errorMessage = nil
    }

    // MARK: - Timer (live elapsed)

    private func startTimer() {
        stopTimer()
        now = Date()
        timer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.now = Date()
            }
        }
    }

    private func stopTimer() {
        timer?.invalidate()
        timer = nil
    }

    // MARK: - Track Polling

    private func startPolling(channelId: Int) {
        stopPolling()
        pollTask = Task { [weak self] in
            var lastTrackIdentity = ""

            // Fetch immediately
            await self?.fetchTrack(channelId: channelId, identity: &lastTrackIdentity)

            while !Task.isCancelled {
                // How long to sleep?
                let sleepSeconds = self?.nextPollDelay() ?? 10
                try? await Task.sleep(for: .seconds(sleepSeconds))
                guard !Task.isCancelled else { break }
                await self?.fetchTrack(channelId: channelId, identity: &lastTrackIdentity)
            }
        }
    }

    /// Sleep until the current track is expected to end, then poll.
    /// Falls back to 3s when there is no full track data availabe.
    private func nextPollDelay() -> TimeInterval {
        guard let track = currentTrack,
            let started = track.startedAt,
            let duration = track.duration,
            duration > 0
        else { return 3 }  // incomplete data — poll quickly

        let remaining = started.addingTimeInterval(TimeInterval(duration)).timeIntervalSince(now)
        return remaining > 0 ? remaining + 1 : 5
    }

    private func stopPolling() {
        pollTask?.cancel()
        pollTask = nil
    }

    private func fetchTrack(channelId: Int, identity: inout String) async {
        guard let track = try? await DIClient.fetchCurrentTrack(channelId: channelId) else {
            return
        }

        let newIdentity = "\(track.displayArtist)|\(track.displayTitle)"
        let changed = newIdentity != identity && !newIdentity.isEmpty && newIdentity != "|"

        currentTrack = track

        if changed {
            identity = newIdentity
            if let artURL = track.fullArtURL {
                currentArtImage = await downloadArt(from: artURL)
            }
        }
    }

    // MARK: - Art Download

    private func downloadArt(from url: URL) async -> NSImage? {
        guard let (data, _) = try? await URLSession.shared.data(from: url) else { return nil }
        return NSImage(data: data)
    }
}
