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
    var lastFMCredentials: LastFMCredentials?
    var now: Date = Date()

    // MARK: - Private

    private var player: AVPlayer?
    private var playStartedAt: Date?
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
        // We never alter playback rate, so use the cheapest time-pitch algorithm
        // (a passthrough at 1.0×) to avoid needless work in the render chain.
        item.audioTimePitchAlgorithm = .varispeed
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
        playStartedAt = Date()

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

    /// Run the 1 Hz elapsed-display tick only while the menu window is on screen.
    func uiBecameVisible() {
        guard isPlaying else { return }
        startTimer()
    }

    func uiBecameHidden() {
        stopTimer()
    }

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

            await self?.fetchTrack(channelId: channelId, identity: &lastTrackIdentity)

            while !Task.isCancelled {
                let sleepSeconds = self?.nextPollDelay() ?? 10
                try? await Task.sleep(for: .seconds(sleepSeconds))
                guard !Task.isCancelled else { break }
                await self?.fetchTrack(channelId: channelId, identity: &lastTrackIdentity)
            }
        }
    }

    /// Sleep until just before the current track is expected to end, then poll.
    /// If no full track data is available, falls back to 15 seconds rather than
    /// polling continuously...
    private func nextPollDelay() -> TimeInterval {
        guard let track = currentTrack,
            let started = track.startedAt,
            let duration = track.duration,
            duration > 0
        else { return 15 }

        let remaining = started.addingTimeInterval(TimeInterval(duration)).timeIntervalSince(Date())

        if remaining > 0 {
            // Poll a second after the expected end so we catch the API flip the
            // moment it happens. We floor at 2s to avoid excessive polling and
            // cap at 30s to avoid waiting too long for a track to end.
            let target = remaining + 1
            return min(max(target, 2), 30)
        } else {
            // Track should have ended and a new one should have stared.
            return 2
        }
    }

    private func stopPolling() {
        pollTask?.cancel()
        pollTask = nil
    }

    private func fetchTrack(channelId: Int, identity: inout String) async {
        guard let track = try? await DIClient.fetchCurrentTrack(channelId: channelId) else {
            return
        }

        let newIdentity = "\(track.started ?? 0)|\(track.displayArtist)|\(track.displayTitle)"
        let changed = newIdentity != identity && !newIdentity.isEmpty && newIdentity != "|"
        let previousTrack = currentTrack
        currentTrack = track

        if changed {
            identity = newIdentity

            await scrobbleIfNeeded(previousTrack)
            await updateNowPlaying(track)

            if let artURL = track.fullArtURL {
                currentArtImage = await downloadArt(from: artURL)
            }
        }
    }

    // MARK: - Scrobbling

    private func scrobbleIfNeeded(_ track: TrackInfo?) async {
        guard let credentials = lastFMCredentials,
            let track,
            !track.displayArtist.isEmpty,
            let started = track.startedAt,
            let duration = track.duration, duration >= 30
        else { return }

        // Last.fm rule: only scrobble once a track has been heard for at least
        // half its length, or 4 minutes, whichever is shorter. `playStartedAt`
        // discounts the portion that aired before we tuned in.
        let listenStart = max(started, playStartedAt ?? started)
        let heard = Date().timeIntervalSince(listenStart)
        guard heard >= min(Double(duration) / 2, 240) else { return }

        await LastFMClient.scrobble(
            credentials: credentials,
            artist: track.displayArtist,
            track: track.displayTitle,
            duration: duration,
            timestamp: Int(started.timeIntervalSince1970)
        )
    }

    private func updateNowPlaying(_ track: TrackInfo) async {
        guard let credentials = lastFMCredentials,
            !track.displayArtist.isEmpty
        else { return }

        await LastFMClient.updateNowPlaying(
            credentials: credentials,
            artist: track.displayArtist,
            track: track.displayTitle,
            duration: track.duration ?? 0
        )
    }

    // MARK: - Art Download

    private func downloadArt(from url: URL) async -> NSImage? {
        guard let (data, _) = try? await URLSession.shared.data(from: url) else { return nil }
        return NSImage(data: data)
    }
}
