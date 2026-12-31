import Foundation

/// The signed-in user's Last.fm session, needed for authenticated calls.
struct LastFMCredentials {
    let sessionKey: String
}

/// Minimal Last.fm client for scrobbling.
///
/// nanodi holds no Last.fm API credentials. Every call goes through the nanodi
/// Last.fm service, which keeps the app's API key and shared secret, signs the
/// request and forwards it to Last.fm. Each user still signs in with their own
/// Last.fm account; the session key that comes back is theirs and is stored
/// only on their Mac.
///
/// The service provides:
/// - `GET /auth?cb=<callback>`: redirects to
///   `https://www.last.fm/api/auth/?api_key=…&cb=<callback>`.
/// - `POST /2.0/`: takes the form parameters below without `api_key` or
///   `api_sig`, adds both (the signature leaves out `format`, as Last.fm
///   requires), forwards to `https://ws.audioscrobbler.com/2.0/` and returns
///   Last.fm's response unchanged.
enum LastFMClient {
    static let serviceURL = URL(string: "https://lastfm.example.com")!
    private static let apiURL = serviceURL.appending(path: "2.0/")

    // MARK: - Web Auth

    /// Builds the browser URL the user visits to authorize nanodi.
    /// `callbackURL` is the local URL Last.fm redirects back to with `?token=`.
    static func authURL(callbackURL: URL) -> URL? {
        var comps = URLComponents(url: serviceURL.appending(path: "auth"), resolvingAgainstBaseURL: false)
        comps?.queryItems = [URLQueryItem(name: "cb", value: callbackURL.absoluteString)]
        return comps?.url
    }

    /// Exchanges a temporary token for a permanent session key + username.
    /// Returns (sessionKey, username) or nil on failure.
    static func getSession(token: String) async -> (key: String, name: String)? {
        let params = [
            "method": "auth.getSession",
            "token": token,
        ]
        guard let data = try? await post(params),
            let response = try? JSONDecoder().decode(SessionResponse.self, from: data)
        else { return nil }
        return (response.session.key, response.session.name)
    }

    private struct SessionResponse: Decodable {
        struct Session: Decodable {
            let name: String
            let key: String
        }
        let session: Session
    }

    // MARK: - Scrobbling

    static func updateNowPlaying(
        credentials: LastFMCredentials,
        artist: String,
        track: String,
        duration: Int
    ) async {
        var params = baseParams(credentials, method: "track.updateNowPlaying")
        params["artist"] = artist
        params["track"] = track
        if duration > 0 { params["duration"] = String(duration) }
        _ = try? await post(params)
    }

    static func scrobble(
        credentials: LastFMCredentials,
        artist: String,
        track: String,
        duration: Int,
        timestamp: Int
    ) async {
        var params = baseParams(credentials, method: "track.scrobble")
        params["artist[0]"] = artist
        params["track[0]"] = track
        params["timestamp[0]"] = String(timestamp)
        if duration > 0 { params["duration[0]"] = String(duration) }
        _ = try? await post(params)
    }

    // MARK: - Private

    private static func baseParams(_ credentials: LastFMCredentials, method: String) -> [String:
        String]
    {
        ["method": method, "sk": credentials.sessionKey]
    }

    /// Sends a call to the nanodi Last.fm service, which signs and forwards it.
    private static func post(_ params: [String: String]) async throws -> Data {
        var all = params
        all["format"] = "json"

        let body =
            all
            .sorted { $0.key < $1.key }
            .map { "\(urlEncode($0.key))=\(urlEncode($0.value))" }
            .joined(separator: "&")

        var request = URLRequest(url: apiURL)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        request.httpBody = body.data(using: .utf8)

        let (data, _) = try await URLSession.shared.data(for: request)
        return data
    }

    /// Percent-encodes a value for an `application/x-www-form-urlencoded` body.
    /// Only RFC 3986 unreserved characters are left untouched, so separators
    /// like `&`, `+` and `=` inside artist/track names can't corrupt the body.
    private static func urlEncode(_ string: String) -> String {
        string.addingPercentEncoding(withAllowedCharacters: formAllowed) ?? string
    }

    private static let formAllowed: CharacterSet = {
        var set = CharacterSet.alphanumerics
        set.insert(charactersIn: "-._~")
        return set
    }()
}
