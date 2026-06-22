import SwiftUI

@main
struct NanodiApp: App {
    @State private var appState = AppState()

    var body: some Scene {
        MenuBarExtra("nanodi", systemImage: "radio.fill") {
            if appState.isLoggedIn {
                VStack(spacing: 0) {
                    // Now Playing strip
                    if let _ = appState.audioPlayer.currentChannel {
                        NowPlayingStrip()
                        Divider()
                    }

                    ChannelListView()
                    Divider()
                    HStack {
                        Text("nanodi")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Spacer()
                        Button("Log Out") {
                            appState.logout()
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
            } else {
                LoginView()
            }
        }
        .menuBarExtraStyle(.window)
        // .environment() injects appState into the view hierarchy.
        // Any child view can access it with @Environment(AppState.self).
        .environment(appState)
    }
}
