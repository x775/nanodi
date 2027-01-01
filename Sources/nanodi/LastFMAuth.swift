import Foundation
import Network

/// A tiny one-shot HTTP server that receives the Last.fm Web Auth callback.
/// Used to implement the openwebscrobbler-style "Log in with Last.fm" flow:
///
/// (1) we spin this up on a random localhost port,
/// (2) point the user at
///     https://www.last.fm/api/auth/?api_key=…&cb=http://127.0.0.1:<port>/callback
/// (3) and the moment they approve, Last.fm redirects back here carrying `?token=…`
/// (4) we grab the token, return a "you can close this tab" page, and
/// (5) hand the token off so the app can exchange it for a permanent session
///
/// Token format per the docs: `<callback>/?token=xxxxxxx`.
final class LastFMCallbackServer: @unchecked Sendable {
    private let listener: NWListener
    private let queue = DispatchQueue(label: "nanodi.session.callback")
    private var connections: [NWConnection] = []
    private var stopped = false

    /// Called exactly once, with the token, on the main actor
    let onToken: @MainActor @Sendable (String) -> Void

    init(onToken: @escaping @MainActor @Sendable (String) -> Void) throws {
        // Accept connections from this Mac only: the browser redirect goes to
        // 127.0.0.1, so there's no reason to listen on other interfaces.
        // Port `.any` ⇒ the OS picks a free ephemeral port.
        let parameters = NWParameters.tcp
        parameters.requiredLocalEndpoint = .hostPort(host: .ipv4(.loopback), port: .any)
        self.listener = try NWListener(using: parameters)
        self.onToken = onToken
    }

    /// Starts the listener and yields the callback URL we should hand to Last.fm.
    func start() async throws -> URL {
        try await withCheckedThrowingContinuation { (cont: CheckedContinuation<URL, Error>) in
            listener.stateUpdateHandler = { [weak self] state in
                guard let self else { return }
                switch state {
                case .ready:
                    let port = self.listener.port?.rawValue ?? 0
                    let url = URL(string: "http://127.0.0.1:\(port)/callback")!
                    cont.resume(returning: url)
                case .failed(let error):
                    cont.resume(throwing: error)
                case .cancelled:
                    if !self.stopped { cont.resume(throwing: CancellationError()) }
                default:
                    break
                }
            }
            listener.newConnectionHandler = { [weak self] conn in
                self?.handle(conn)
            }
            listener.start(queue: queue)
        }
    }

    /// Stops listening and tears down any in-flight connections.
    func stop() {
        guard !stopped else { return }
        stopped = true
        listener.cancel()
        for conn in connections { conn.cancel() }
        connections.removeAll()
    }

    // MARK: - Private

    private func handle(_ conn: NWConnection) {
        connections.append(conn)
        conn.start(queue: queue)
        conn.receive(minimumIncompleteLength: 1, maximumLength: 64 * 1024) { [weak self] data, _, isComplete, _ in
            if let data, let request = String(data: data, encoding: .utf8),
               let token = Self.token(from: request) {
                self?.accept(token: token)
            }
            self?.respond(to: conn)
            if isComplete { conn.cancel() }
        }
    }

    /// Fires the callback once and shuts the server down.
    private func accept(token: String) {
        guard !stopped else { return }
        stopped = true
        listener.cancel()
        let handler = onToken
        Task { @MainActor in handler(token) }
    }

    private func respond(to conn: NWConnection) {
        let html = """
        <!DOCTYPE html><html><head><meta charset="utf-8"><title>nanodi</title>\
        <style>body{font-family:-apple-system,sans-serif;text-align:center;\
        margin-top:18vh;color:#222}h1{font-weight:600}</style></head>\
        <body><h1>✅ nanodi connected</h1>\
        <p>You can close this tab and return to nanodi.</p></body></html>
        """
        let body = html.data(using: .utf8) ?? Data()
        let head = "HTTP/1.1 200 OK\r\nContent-Type: text/html; charset=utf-8\r\n"
                  + "Content-Length: \(body.count)\r\nConnection: close\r\n\r\n"
        conn.send(content: head.data(using: .utf8)! + body, completion: .contentProcessed { _ in })
    }

    /// Parses the HTTP request line `GET /callback?token=… HTTP/1.1`.
    private static func token(from request: String) -> String? {
        guard let firstLine = request.split(separator: "\n").first else { return nil }
        // GET <path> HTTP/1.1
        let parts = firstLine.split(separator: " ")
        guard parts.count >= 2 else { return nil }
        guard let comps = URLComponents(string: String(parts[1])),
              let query = comps.queryItems
        else { return nil }
        return query.first(where: { $0.name == "token" })?.value
    }
}
