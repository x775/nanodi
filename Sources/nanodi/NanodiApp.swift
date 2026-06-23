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
        MenuBarExtra {
            menuContent
        } label: {
            MenuBarIcon(isPlaying: appState.audioPlayer.isPlaying)
        }
        .menuBarExtraStyle(.window)
        .environment(appState)
    }

    @ViewBuilder
    private var menuContent: some View {
        Group {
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
                                HStack(spacing: 4) {
                                    Text("nanodi —")
                                        .font(.caption)
                                        .foregroundStyle(foregroundColor)
                                        .fixedSize()
                                    MarqueeText(
                                        text: appState.isScrobbling
                                            ? "scrobbling as \(appState.lastFMUsername ?? "?")"
                                            : "not scrobbling",
                                        font: .caption,
                                        color: foregroundColor
                                    )
                                }
                            }
                            .buttonStyle(.plain)
                            .onHover { isHoveringScrobble = $0 }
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
                    .frame(width: 300)
                    .onAppear {
                        if appState.channels.isEmpty && !appState.isLoading {
                            Task { await appState.loadChannels() }
                        }
                        appState.audioPlayer.uiBecameVisible()
                    }
                    .onDisappear {
                        appState.audioPlayer.uiBecameHidden()
                    }
                }
            } else {
                LoginView()
            }
        }
    }
}

/// The menu-bar status item icon: a `radio` outline when idle, and a `waveform`
/// while audio is actively playing (reverting to `radio` when paused or stopped).
private struct MenuBarIcon: View {
    let isPlaying: Bool

    var body: some View {
        Image(systemName: isPlaying ? "waveform" : "radio")
            .accessibilityLabel(isPlaying ? "nanodi — playing" : "nanodi")
    }
}
