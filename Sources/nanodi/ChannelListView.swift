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
                List {
                    let channels = appState.filteredChannels
                    let favCount = channels.prefix(while: { appState.favoriteIDs.contains($0.id) })
                        .count

                    ForEach(Array(channels.enumerated()), id: \.element.id) { index, channel in
                        // Divider between favorites and the rest
                        if index == favCount, favCount > 0, !appState.favoriteIDs.isEmpty {
                            HStack {
                                Text("All channels")
                                    .font(.caption)
                                    .foregroundStyle(.tertiary)
                                Spacer()
                            }
                            .padding(.vertical, 2)
                        }

                        channelRow(channel)
                    }
                }
                .listStyle(.plain)
            }
        }
        .frame(height: 400)
    }

    @ViewBuilder
    private func channelRow(_ channel: Channel) -> some View {
        let isCurrent = appState.audioPlayer.currentChannel?.id == channel.id
        let isLastPlayed = !isCurrent && channel.id == appState.lastPlayedChannelID
        let isFavorite = appState.favoriteIDs.contains(channel.id)

        HStack(spacing: 8) {
            // Thumbnail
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
                HStack(spacing: 4) {
                    if isCurrent {
                        NowPlayingBars()
                    }
                    Text(channel.name)
                        .font(.body)
                        .lineLimit(1)
                        .foregroundStyle(isCurrent ? .blue : .primary)
                }
                if let desc = channel.description, !desc.isEmpty {
                    Text(desc)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }

            Spacer()

            // Favorite star
            Button {
                appState.toggleFavorite(channel)
            } label: {
                Image(systemName: isFavorite ? "star.fill" : "star")
                    .font(.caption)
                    .foregroundStyle(isFavorite ? Color.yellow : .secondary)
            }
            .buttonStyle(.plain)
        }
        .padding(.vertical, 2)
        .contentShape(Rectangle())
        // Highlight last-played channel with a subtle background
        .background(isLastPlayed ? Color.blue.opacity(0.08) : Color.clear)
        .onTapGesture {
            appState.playChannel(channel)
        }
    }
}

// MARK: - Now Playing Bars

private struct NowPlayingBars: View {
    @State private var animating = false

    var body: some View {
        HStack(spacing: 1.5) {
            ForEach(0..<3) { i in
                RoundedRectangle(cornerRadius: 1)
                    .fill(Color.blue)
                    .frame(width: 2.5, height: animating ? 8 : 4)
                    .animation(
                        .easeInOut(duration: 0.4)
                            .repeatForever()
                            .delay(Double(i) * 0.15),
                        value: animating
                    )
            }
        }
        .onAppear { animating = true }
    }
}
