import Foundation

enum DIClient {
    static let baseURL = "https://api.audioaddict.com/v1/di"

    // MARK: - Fetch Channels

    static func fetchChannels() async throws -> [Channel] {
        guard let url = URL(string: "\(baseURL)/channel_filters") else {
            throw DIClientError.invalidURL
        }

        let request = URLRequest(url: url)
        let (data, response) = try await URLSession.shared.data(for: request)

        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            let code = (response as? HTTPURLResponse)?.statusCode ?? 0
            throw DIClientError.httpError(code)
        }

        do {
            let filters = try JSONDecoder().decode([ChannelFilter].self, from: data)
            var channels: [Channel] = []
            for filter in filters {
                if let filterChannels = filter.channels {
                    channels.append(contentsOf: filterChannels)
                }
            }
            var seen = Set<Int>()
            channels = channels.filter { seen.insert($0.id).inserted }
            return channels
        } catch {
            throw DIClientError.decodingError(error)
        }
    }

    // MARK: - Track History (Now Playing)

    /// Fetches the currently playing track for a channel.
    /// Returns the first item from the track history (most recent = now playing).
    static func fetchCurrentTrack(channelId: Int) async throws -> TrackInfo? {
        guard let url = URL(string: "\(baseURL)/track_history/channel/\(channelId)") else {
            return nil
        }

        let request = URLRequest(url: url)
        let (data, _) = try await URLSession.shared.data(for: request)

        let items = try? JSONDecoder().decode([TrackInfo].self, from: data)
        return items?.first
    }

    // MARK: - URL Helpers

    static func urlEncode(_ string: String) -> String {
        string.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? string
    }

    /// Converts a protocol-relative image URL (//cdn...) to a full https URL.
    static func fullImageURL(from raw: String?, size: Int) -> URL? {
        guard let raw else { return nil }
        // Strip template parameters like {?size,height,width,quality,pad}
        let clean = raw.replacingOccurrences(of: "{?size,height,width,quality,pad}", with: "")
        let full = clean.hasPrefix("//") ? "https:\(clean)" : clean
        return URL(string: "\(full)?size=\(size)x\(size)")
    }
}

// MARK: - Models

/// Currently playing track info from the track_history API.
struct TrackInfo: Codable {
    let artist: String?
    let title: String?
    let track: String?
    let duration: Int?
    let started: Int?
    let artURL: String?
    let votes: TrackVotes?

    enum CodingKeys: String, CodingKey {
        case artist, title, track, duration, started, votes
        case artURL = "art_url"
    }

    /// Best available display name for the track.
    var displayArtist: String { artist ?? "" }
    var displayTitle: String { title ?? track ?? "Unknown" }

    /// The start time as a Date (Unix timestamp from API).
    var startedAt: Date? {
        guard let started else { return nil }
        return Date(timeIntervalSince1970: TimeInterval(started))
    }

    /// Full image URL for album art, sized for the Now Playing strip (128px).
    var fullArtURL: URL? {
        DIClient.fullImageURL(from: artURL, size: 128)
    }
}

struct TrackVotes: Codable {
    let up: Int?
    let down: Int?
}

struct Channel: Codable, Identifiable {
    let id: Int
    let key: String
    let name: String
    let description: String?
    let assetURL: String?
    let images: ChannelImages?

    enum CodingKeys: String, CodingKey {
        case id, key, name, description, images
        case assetURL = "asset_url"
    }

    var imageURL: URL? {
        if let compact = images?.compact ?? images?.square ?? images?.default {
            return DIClient.fullImageURL(from: compact, size: 64)
        }
        return DIClient.fullImageURL(from: assetURL, size: 64)
    }
}

struct ChannelImages: Codable {
    let square: String?
    let `default`: String?
    let compact: String?
}

struct ChannelFilter: Codable {
    let id: Int?
    let key: String?
    let name: String?
    let channels: [Channel]?
}

// MARK: - Errors

enum DIClientError: LocalizedError {
    case httpError(Int)
    case networkError(Error)
    case decodingError(Error)
    case invalidURL

    var errorDescription: String? {
        switch self {
        case .httpError(let code):
            return "Server error (\(code))"
        case .networkError(let err):
            return "Network error: \(err.localizedDescription)"
        case .decodingError(let err):
            return "Data error: \(err.localizedDescription)"
        case .invalidURL:
            return "Invalid URL"
        }
    }
}
