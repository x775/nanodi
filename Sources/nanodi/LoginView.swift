import SwiftUI

struct LoginView: View {
    @Environment(AppState.self) private var appState
    @State private var listenKey: String = ""

    var body: some View {
        VStack(spacing: 12) {
            Text("Enter your di.fm listen key")
                .font(.headline)

            TextField("xxxxxxxxxxxx", text: $listenKey)
                .textFieldStyle(.roundedBorder)
                .disabled(appState.isLoading)
                .onSubmit {
                    appState.setListenKey(listenKey)
                }

            if let error = appState.errorMessage {
                Text(error)
                    .font(.caption)
                    .foregroundStyle(.red)
            }

            Button("Save") {
                appState.setListenKey(listenKey)
            }
            .disabled(listenKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            .buttonStyle(.borderedProminent)
        }
        .padding()
        .frame(width: 300)
    }
}
