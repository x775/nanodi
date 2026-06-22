import SwiftUI

struct ChannelListView: View {
    @Environment(AppState.self) private var appState

    var body: some View {
        VStack(spacing: 0) {
            TextField(
                "Search channels...",
                text: Binding(
                    get: { appState.searchText },
                    set: { appState.searchText = $0 }
                )
            )
            .textFieldStyle(.roundedBorder)
            .padding(.horizontal, 8)
            .padding(.vertical, 6)

            if appState.isLoading {
                Spacer()
                ProgressView()
                    .controlSize(.small)
                Spacer()
            } else if let error = appState.errorMessage {
                Text(error)
                    .font(.caption)
                    .foregroundStyle(.red)
                    .padding()
            } else {
                List(appState.filteredChannels) { channel in
                    let isCurrentChannel = appState.audioPlayer.currentChannel?.id == channel.id

                    HStack(spacing: 8) {
                        // Channel thumbnail
                        AsyncImage(url: channel.imageURL) { phase in
                            switch phase {
                            case .success(let image):
                                image
                                    .resizable()
                                    .aspectRatio(contentMode: .fill)
                                    .frame(width: 32, height: 32)
                                    .cornerRadius(4)
                            case .failure:
                                Image(systemName: "music.note")
                                    .frame(width: 32, height: 32)
                                    .foregroundStyle(.secondary)
                            default:
                                ProgressView()
                                    .controlSize(.small)
                                    .frame(width: 32, height: 32)
                            }
                        }

                        // Channel info
                        VStack(alignment: .leading, spacing: 2) {
                            Text(channel.name)
                                .font(.body)
                                .lineLimit(1)
                                .foregroundStyle(isCurrentChannel ? .blue : .primary)
                            if let desc = channel.description, !desc.isEmpty {
                                Text(desc)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }
                        }
                    }
                    .padding(.vertical, 2)
                    .contentShape(Rectangle())
                    .onTapGesture {
                        appState.playChannel(channel)
                    }
                }
                .listStyle(.plain)
            }
        }
        .frame(height: 400)
    }
}
