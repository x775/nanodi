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

    /// Channels filtered by search text, sorted alphabetically.
    var filteredChannels: [Channel] {
        let sorted = channels.sorted {
            $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
        }
        if searchText.isEmpty { return sorted }
        return sorted.filter { $0.name.localizedCaseInsensitiveContains(searchText) }
    }

    init() {
        if let savedKey = UserDefaults.standard.string(forKey: "listen_key") {
            listenKey = savedKey
            isLoggedIn = true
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

    func logout() {
        UserDefaults.standard.removeObject(forKey: "listen_key")
        listenKey = nil
        isLoggedIn = false
        errorMessage = nil
        channels = []
        searchText = ""
    }
}
