import SwiftUI

struct NowPlayingStrip: View {
    @Environment(AppState.self) private var appState

    private var player: AudioPlayer { appState.audioPlayer }

    var body: some View {
        HStack(spacing: 10) {
            // Album art
            if let image = player.currentArtImage {
                Image(nsImage: image)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
                    .frame(width: 48, height: 48)
                    .cornerRadius(4)
            } else {
                RoundedRectangle(cornerRadius: 4)
                    .fill(.quaternary)
                    .frame(width: 48, height: 48)
                    .overlay {
                        Image(systemName: "music.note")
                            .foregroundStyle(.secondary)
                    }
            }

            // Track info
            VStack(alignment: .leading, spacing: 2) {
                // Artist
                if let track = player.currentTrack {
                    Text(
                        track.displayArtist.isEmpty
                            ? player.currentChannel?.name ?? "" : track.displayArtist
                    )
                    .font(.subheadline)
                    .fontWeight(.medium)
                    .lineLimit(1)
                    Text(track.displayTitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                } else {
                    Text(player.currentChannel?.name ?? "")
                        .font(.subheadline)
                        .fontWeight(.medium)
                        .lineLimit(1)
                    Text("Loading...")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                // Time + votes: "1:23 / 4:30          ▲42 ▼3"
                HStack(spacing: 4) {
                    if let track = player.currentTrack, track.duration ?? 0 > 0 {
                        Text("\(player.elapsedDisplay) / \(player.durationDisplay)")
                            .font(.caption2)
                            .foregroundStyle(.tertiary)
                    }
                    Spacer()
                    if let votes = player.currentTrack?.votes {
                        if let up = votes.up {
                            Label("\(up)", systemImage: "hand.thumbsup.fill")
                                .font(.caption2)
                                .foregroundStyle(.tertiary)
                        }
                        if let down = votes.down {
                            Label("\(down)", systemImage: "hand.thumbsdown.fill")
                                .font(.caption2)
                                .foregroundStyle(.tertiary)
                        }
                    }
                }
            }

            Spacer()

            // Controls
            HStack(spacing: 8) {
                Button {
                    player.togglePlayPause()
                } label: {
                    Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                        .font(.title3)
                }
                .buttonStyle(.plain)

                Button {
                    player.stop()
                } label: {
                    Image(systemName: "stop.fill")
                        .font(.title3)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)

        // Error message
        if let err = player.errorMessage {
            Text(err)
                .font(.caption)
                .foregroundStyle(.red)
                .lineLimit(2)
                .padding(.horizontal, 12)
                .padding(.bottom, 4)
        }
    }
}
