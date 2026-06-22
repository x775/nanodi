import SwiftUI

struct ScrobbleSettingsView: View {
    @Environment(AppState.self) private var appState
    let onDismiss: () -> Void

    var body: some View {
        VStack(spacing: 14) {
            Text("Last.fm Scrobbling")
                .font(.headline)

            if appState.isScrobbling {
                Text("Connected as \(appState.lastFMUsername ?? "Last.fm user")")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                HStack(spacing: 16) {
                    Button("Close") { onDismiss() }
                    Button("Disconnect", role: .destructive) {
                        appState.clearScrobbling()
                        onDismiss()
                    }
                }
            } else if appState.isAwaitingLastFMLogin {
                VStack(spacing: 8) {
                    ProgressView()
                        .controlSize(.small)
                    Text("Complete the login in your browser…")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)

                Button("Cancel") {
                    appState.cancelLastFMLogin()
                    onDismiss()
                }
            } else {
                Button {
                    appState.startLastFMLogin()
                } label: {
                    Label("Log in with Last.fm", systemImage: "music.note")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)

                if let error = appState.lastFMLoginError {
                    Text(error)
                        .font(.caption)
                        .foregroundStyle(.red)
                        .multilineTextAlignment(.center)
                } else {
                    Text("Opens last.fm in your browser. Approve nanodi and you're done.")
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                        .multilineTextAlignment(.center)
                }
            }
        }
        .padding()
        .frame(width: 300)
    }
}