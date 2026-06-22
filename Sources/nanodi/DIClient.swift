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
