import SwiftUI

@main
struct NanodiApp: App {
    @State private var appState = AppState()

    var body: some Scene {
        MenuBarExtra("nanodi", systemImage: "radio.fill") {
            if appState.isLoggedIn {
                // TODO: main player UI in future steps
                VStack {
                    Text("Logged in!")
                        .font(.headline)
                    Text("Player coming soon...")
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    Divider()

                    Button("Log Out") {
                        appState.logout()
                    }
                }
                .padding()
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
