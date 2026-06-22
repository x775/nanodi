import SwiftUI

@main
struct NanodiApp: App {
    @State private var appState = AppState()

    var body: some Scene {
        MenuBarExtra("nanodi", systemImage: "radio.fill") {
            if appState.isLoggedIn {
                VStack(spacing: 0) {
                    // Now Playing strip (only visible when a channel is playing)
                    if let channel = appState.audioPlayer.currentChannel {
                        VStack(spacing: 4) {
                            Text(channel.name)
                                .font(.headline)
                                .lineLimit(1)

                            if let err = appState.audioPlayer.errorMessage {
                                Text(err)
                                    .font(.caption)
                                    .foregroundStyle(.red)
                                    .lineLimit(2)
                            }

                            HStack {
                                Button {
                                    appState.audioPlayer.togglePlayPause()
                                } label: {
                                    Image(
                                        systemName: appState.audioPlayer.isPlaying
                                            ? "pause.fill"
                                            : "play.fill"
                                    )
                                }
                                .buttonStyle(.plain)

                                Button {
                                    appState.audioPlayer.stop()
                                } label: {
                                    Image(systemName: "stop.fill")
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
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
