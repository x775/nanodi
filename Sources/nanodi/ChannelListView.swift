import SwiftUI

struct ChannelListView: View {
    @Environment(AppState.self) private var appState

    var body: some View {
        VStack(spacing: 0) {
            // Search bar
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
                    ChannelRow(channel: channel)
                }
                .listStyle(.plain)
            }
        }
        .frame(height: 400)
    }

}

// MARK: - Channel Row

private struct ChannelRow: View {
    @Environment(AppState.self) private var appState
    let channel: Channel
    @State private var isHovering = false

    var body: some View {
        let isCurrent = appState.audioPlayer.currentChannel?.id == channel.id
        let isFavorite = appState.favoriteIDs.contains(channel.id)

        HStack(spacing: 8) {
            // Thumbnail + channel info — tapping this area plays the channel.
            HStack(spacing: 8) {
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
            }
            .contentShape(Rectangle())
            .onTapGesture {
                appState.playChannel(channel)
            }

            Button {
                appState.toggleFavorite(channel)
            } label: {
                Image(systemName: isFavorite ? "star.fill" : "star")
                    .font(.caption)
                    .foregroundStyle(isFavorite ? Color.yellow : .secondary)
            }
            .buttonStyle(.plain)
        }
        .padding(.vertical, 4)
        .padding(.horizontal, 6)
        .background(
            RoundedRectangle(cornerRadius: 6)
                .fill(isHovering ? Color.primary.opacity(0.1) : Color.clear)
        )
        .listRowSeparator(.hidden)
        .onHover { hovering in
            isHovering = hovering
        }
    }
}

// MARK: - Now Playing Bars

/// Animated equalizer bars — three small rectangles that pulse up and down
/// with staggered timing, indicating "this channel is currently playing."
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
