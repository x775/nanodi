import SwiftUI

@main
struct NanodiApp: App {
    @State private var appState = AppState()

    var body: some Scene {
        MenuBarExtra("nanodi", systemImage: "radio.fill") {
            if appState.isLoggedIn {
                VStack(spacing: 0) {
                    if appState.audioPlayer.currentChannel != nil {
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
            } else {
                LoginView()
            }
        }
        .menuBarExtraStyle(.window)
        .environment(appState)
    }
}
