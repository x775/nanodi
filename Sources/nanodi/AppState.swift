import SwiftUI

@MainActor
@Observable
final class AppState {
    var isLoggedIn: Bool = false
    var listenKey: String?
    var isLoading: Bool = false
    var errorMessage: String?

    init() {
        if let savedKey = UserDefaults.standard.string(forKey: "listen_key") {
            listenKey = savedKey
            isLoggedIn = true
            // TODO: auto-load channels here.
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
    }

    func logout() {
        UserDefaults.standard.removeObject(forKey: "listen_key")
        listenKey = nil
        isLoggedIn = false
        errorMessage = nil
    }
}
