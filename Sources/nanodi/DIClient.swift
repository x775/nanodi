import Foundation

enum DIClient {
    static let baseURL = "https://api.audioaddict.com/v1/di"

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

        // API returns an array of ChannelFilter objects, each containing channels.
        do {
            let filters = try JSONDecoder().decode([ChannelFilter].self, from: data)
            var channels: [Channel] = []
            for filter in filters {
                if let filterChannels = filter.channels {
                    channels.append(contentsOf: filterChannels)
                }
            }
            // Remove duplicates (same channel might appear in multiple filters)
            var seen = Set<Int>()
            channels = channels.filter { seen.insert($0.id).inserted }
            return channels
        } catch {
            throw DIClientError.decodingError(error)
        }
    }

    /// Encodes a string for use in a URL query parameter.
    static func urlEncode(_ string: String) -> String {
        string.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? string
    }
}

struct Channel: Codable, Identifiable {
    let id: Int
    let key: String
    let name: String
    let description: String?
}

struct ChannelFilter: Codable {
    let id: Int?
    let key: String?
    let name: String?
    let channels: [Channel]?
}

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
