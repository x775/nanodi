import CryptoKit
import Foundation

/// Credentials needed to make authenticated Last.fm calls.
struct LastFMCredentials {
    let apiKey: String
    let secret: String
    let sessionKey: String
}

/// Minimal Last.fm client for scrobbling.
/// Flow: one click opens the browser → Last.fm redirects back to a
/// local callback carrying a token → we exchange it for a permanent
/// session key. No manual copy/paste.
enum LastFMClient {
    private static let baseURL = "https://ws.audioscrobbler.com/2.0/"

    // MARK: - Web Auth

    /// Builds the browser URL the user visits to authorize nanodi.
    /// `callbackURL` is the local URL Last.fm redirects back to with `?token=`;
    /// pass it as `cb=` (the docs allow overriding the registered callback).
    static func authURL(apiKey: String, callbackURL: URL) -> URL? {
        var comps = URLComponents(string: "https://www.last.fm/api/auth")!
        comps.queryItems = [
            URLQueryItem(name: "api_key", value: apiKey),
            URLQueryItem(name: "cb", value: callbackURL.absoluteString),
        ]
        return comps.url
    }

    /// Exchanges a temporary token for a permanent session key + username.
    /// Returns (sessionKey, username) or nil on failure.
    static func getSession(apiKey: String, secret: String, token: String) async -> (
        key: String, name: String
    )? {
        let params = [
            "method": "auth.getSession",
            "api_key": apiKey,
            "token": token,
        ]
        guard let data = try? await signedPost(params, secret: secret),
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

    /// Tells Last.fm what's currently playing.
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
        _ = try? await signedPost(params, secret: credentials.secret)
    }

    /// Submits a scrobble.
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
        _ = try? await signedPost(params, secret: credentials.secret)
    }

    // MARK: - Private

    private static func baseParams(_ credentials: LastFMCredentials, method: String) -> [String:
        String]
    {
        ["method": method, "api_key": credentials.apiKey, "sk": credentials.sessionKey]
    }

    private static func signedPost(_ params: [String: String], secret: String) async throws -> Data
    {
        guard let url = URL(string: baseURL) else { throw URLError(.badURL) }

        let sig = sign(params, secret: secret)
        var all = params
        all["api_sig"] = sig
        all["format"] = "json"

        let body =
            all
            .sorted { $0.key < $1.key }
            .map { "\(urlEncode($0.key))=\(urlEncode($0.value))" }
            .joined(separator: "&")

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        request.httpBody = body.data(using: .utf8)

        let (data, _) = try await URLSession.shared.data(for: request)
        return data
    }

    private static func sign(_ params: [String: String], secret: String) -> String {
        let raw =
            params
            .sorted { $0.key < $1.key }
            .map { "\($0.key)\($0.value)" }
            .joined()
            + secret
        let digest = Insecure.MD5.hash(data: raw.data(using: .utf8) ?? Data())
        return digest.map { String(format: "%02x", $0) }.joined()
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
