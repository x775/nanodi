import SwiftUI

@main
struct NanodiApp: App {
    @State private var appState = AppState()
    @State private var showScrobbleSettings = false
    @State private var isHoveringScrobble = false

    private var foregroundColor: Color {
        if appState.isScrobbling { return .red }
        return isHoveringScrobble ? .primary : .secondary
    }

    var body: some Scene {
        MenuBarExtra("nanodi", systemImage: "radio.fill") {
            if appState.isLoggedIn {
                if showScrobbleSettings {
                    ScrobbleSettingsView {
                        showScrobbleSettings = false
                    }
                } else {
                    VStack(spacing: 0) {
                        if appState.audioPlayer.currentChannel != nil {
                            NowPlayingStrip()
                            Divider()
                        }

                        ChannelListView()
                        Divider()
                        HStack {
                            Button {
                                showScrobbleSettings = true
                            } label: {
                                Text(appState.isScrobbling
                                    ? "nanodi — scrobbling as \(appState.lastFMUsername ?? "?")"
                                    : "nanodi — not scrobbling")
                                    .font(.caption)
                                    .foregroundStyle(foregroundColor)
                            }
                            .buttonStyle(.plain)
                            .onHover { isHoveringScrobble = $0 }
                            Spacer()
                            Button("Log Out") {
                                appState.logout()
                            }
                            Button("Quit") {
                                NSApplication.shared.terminate(nil)
                            }
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                    }
                    .onAppear {
                        if appState.channels.isEmpty && !appState.isLoading {
                            Task { await appState.loadChannels() }
                        }
                    }
                }
            } else {
                LoginView()
            }
        }
        .menuBarExtraStyle(.window)
        .environment(appState)
    }
}
