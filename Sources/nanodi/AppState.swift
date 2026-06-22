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

    // Last.fm scrobbling
    // ... a few things to note: the API key and shared secret comes
    // from the dedicated Secrets.swift file. The actual session key
    // (specific to your user) is retrieved from the browser callback.
    // If you are running this locally, you will need to create an
    // API account and set up a local callback URL.
    var lastFMSessionKey: String?
    var lastFMUsername: String?
    var isAwaitingLastFMLogin: Bool = false
    var lastFMLoginError: String?

    let lastFMAPIKey = Secrets.lastFMAPIKey
    let lastFMSecret = Secrets.lastFMSecret

    var isScrobbling: Bool {
        lastFMSessionKey != nil
    }

    let audioPlayer = AudioPlayer()

    /// Channels filtered by search. The currently playing channel is always
    /// at the top, followed by favorites, then the rest alphabetically.
    var filteredChannels: [Channel] {
        let sorted = channels.sorted {
            $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
        }
        let base =
            searchText.isEmpty
            ? sorted
            : sorted.filter { $0.name.localizedCaseInsensitiveContains(searchText) }

        var result = base

        // Move currently playing channel to the top
        if let current = audioPlayer.currentChannel,
            let index = result.firstIndex(where: { $0.id == current.id })
        {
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

        // Restore Last.fm session
        lastFMSessionKey = UserDefaults.standard.string(forKey: "lastfm_session_key")
        lastFMUsername = UserDefaults.standard.string(forKey: "lastfm_username")
        syncScrobbleCredentials()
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

    /// Save the session key obtained after authorization.
    func setLastFMSession(sessionKey: String, username: String) {
        UserDefaults.standard.set(sessionKey, forKey: "lastfm_session_key")
        UserDefaults.standard.set(username, forKey: "lastfm_username")
        lastFMSessionKey = sessionKey
        lastFMUsername = username
        syncScrobbleCredentials()
    }

    private func syncScrobbleCredentials() {
        audioPlayer.lastFMCredentials = lastFMSessionKey.map {
            LastFMCredentials(apiKey: lastFMAPIKey, secret: lastFMSecret, sessionKey: $0)
        }
    }

    func clearScrobbling() {
        UserDefaults.standard.removeObject(forKey: "lastfm_session_key")
        UserDefaults.standard.removeObject(forKey: "lastfm_username")
        lastFMSessionKey = nil
        lastFMUsername = nil
        syncScrobbleCredentials()
    }

    // MARK: - Last.fm Web Auth

    /// The ephemeral HTTP server listening for the Last.fm `cb` redirect.
    private var callbackServer: LastFMCallbackServer?

    /// Kick off the one-click login: start a local callback server, open the
    /// browser to last.fm's authorization page, then wait for the redirect.
    func startLastFMLogin() {
        guard !isAwaitingLastFMLogin, !lastFMAPIKey.isEmpty, !lastFMSecret.isEmpty else { return }
        lastFMLoginError = nil
        isAwaitingLastFMLogin = true
        callbackServer?.stop()

        do {
            callbackServer = try LastFMCallbackServer { [weak self] token in
                self?.completeLastFMLogin(token: token)
            }
        } catch {
            lastFMLoginError = "Could not start login session."
            isAwaitingLastFMLogin = false
            return
        }

        Task { [weak self] in
            guard let self, let server = self.callbackServer else { return }
            do {
                let callbackURL = try await server.start()
                guard
                    let authURL = LastFMClient.authURL(
                        apiKey: self.lastFMAPIKey,
                        callbackURL: callbackURL
                    )
                else {
                    self.lastFMLoginError = "Could not build authorisation URL."
                    self.isAwaitingLastFMLogin = false
                    server.stop()
                    return
                }
                NSWorkspace.shared.open(authURL)
            } catch {
                self.lastFMLoginError = "Could not start login session."
                self.isAwaitingLastFMLogin = false
                server.stop()
            }
        }
    }

    /// Called from the callback server when last.fm redirects back with a token.
    private func completeLastFMLogin(token: String) {
        callbackServer?.stop()
        callbackServer = nil

        Task { [weak self] in
            guard let self else { return }
            let session = await LastFMClient.getSession(
                apiKey: self.lastFMAPIKey,
                secret: self.lastFMSecret,
                token: token
            )
            self.isAwaitingLastFMLogin = false
            guard let session else {
                self.lastFMLoginError = "Last.fm authorisation failed."
                return
            }
            self.lastFMLoginError = nil
            self.setLastFMSession(sessionKey: session.key, username: session.name)
        }
    }

    /// Abort an in-flight login (user dismissed the dialog or cancelled).
    func cancelLastFMLogin() {
        callbackServer?.stop()
        callbackServer = nil
        isAwaitingLastFMLogin = false
        lastFMLoginError = nil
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
