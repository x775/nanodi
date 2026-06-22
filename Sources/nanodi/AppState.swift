import SwiftUI

@MainActor
@Observable
final class AppState {
    var isLoggedIn: Bool = false
    var listenKey: String?
    var isLoading: Bool = false
    var errorMessage: String?
    var channels: [Channel] = []
    var searchText: String = ""
    var favoriteIDs: Set<Int> = []

    let audioPlayer = AudioPlayer()

    /// Channels filtered by search. The currently playing channel is always
    /// at the top, followed by favorites, then the rest alphabetically.
    var filteredChannels: [Channel] {
        let sorted = channels.sorted {
            $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
        }
        let base = searchText.isEmpty
            ? sorted
            : sorted.filter { $0.name.localizedCaseInsensitiveContains(searchText) }

        var result = base

        // Move currently playing channel to the top
        if let current = audioPlayer.currentChannel,
           let index = result.firstIndex(where: { $0.id == current.id }) {
            result.remove(at: index)
            result.insert(current, at: 0)
        }

        // Then partition: favorites first (the current channel is already at index 0)
        guard !favoriteIDs.isEmpty else { return result }

        let favs = result.filter { favoriteIDs.contains($0.id) }
        let rest = result.filter { !favoriteIDs.contains($0.id) }
        return favs + rest
    }

    init() {
        if let savedKey = UserDefaults.standard.string(forKey: "listen_key") {
            listenKey = savedKey
            isLoggedIn = true
        }

        if let ids = UserDefaults.standard.array(forKey: "favorite_ids") as? [Int] {
            favoriteIDs = Set(ids)
        }
    }

    func setListenKey(_ key: String) {
        let trimmed = key.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            errorMessage = "Please paste your Listen Key."
            return
        }

        UserDefaults.standard.set(trimmed, forKey: "listen_key")
        listenKey = trimmed
        isLoggedIn = true
        errorMessage = nil

        Task { await loadChannels() }
    }

    func loadChannels() async {
        isLoading = true
        errorMessage = nil

        do {
            channels = try await DIClient.fetchChannels()
        } catch {
            errorMessage = "Failed to load channels: \(error.localizedDescription)"
        }

        isLoading = false
    }

    func playChannel(_ channel: Channel) {
        guard let key = listenKey else { return }

        let quality = "premium_high"
        let encodedChannel = DIClient.urlEncode(channel.key)
        let encodedKey = DIClient.urlEncode(key)
        let urlString =
            "https://listen.di.fm/\(quality)/\(encodedChannel).pls?listen_key=\(encodedKey)"

        guard let url = URL(string: urlString) else { return }
        audioPlayer.play(channel: channel, streamURL: url)
    }

    func toggleFavorite(_ channel: Channel) {
        if favoriteIDs.contains(channel.id) {
            favoriteIDs.remove(channel.id)
        } else {
            favoriteIDs.insert(channel.id)
        }
        UserDefaults.standard.set(Array(favoriteIDs), forKey: "favorite_ids")
    }

    func logout() {
        audioPlayer.stop()
        UserDefaults.standard.removeObject(forKey: "listen_key")
        listenKey = nil
        isLoggedIn = false
        errorMessage = nil
        channels = []
        searchText = ""
    }
}
