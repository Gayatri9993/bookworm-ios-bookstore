import Foundation

enum APIError: LocalizedError {
    case server(String)
    case unauthorized
    case offline

    var errorDescription: String? {
        switch self {
        case .server(let message): message
        case .unauthorized: "Please sign in again."
        case .offline: "Can't reach the bookstore right now. Check your connection and try again."
        }
    }
}

@MainActor
final class APIClient {
    let baseURL: URL
    var token: String?
    /// Called when a request made with a token is rejected (expired or invalid session).
    var onUnauthorized: (() -> Void)?

    private let session: URLSession

    init(baseURL: URL, session: URLSession? = nil) {
        self.baseURL = baseURL
        if let session {
            self.session = session
        } else {
            let configuration = URLSessionConfiguration.ephemeral
            configuration.timeoutIntervalForRequest = 15
            configuration.timeoutIntervalForResource = 30
            self.session = URLSession(configuration: configuration)
        }
    }

    // MARK: Decoding

    nonisolated(unsafe) private static let fractionalFormatter: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f
    }()

    nonisolated(unsafe) private static let plainFormatter = ISO8601DateFormatter()

    /// The API returns ISO 8601 timestamps with milliseconds (`2026-01-02T03:04:05.000Z`).
    static func makeDecoder() -> JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .custom { decoder in
            let raw = try decoder.singleValueContainer().decode(String.self)
            if let date = fractionalFormatter.date(from: raw) ?? plainFormatter.date(from: raw) {
                return date
            }
            throw DecodingError.dataCorrupted(
                .init(codingPath: decoder.codingPath, debugDescription: "Invalid date"))
        }
        return decoder
    }

    // MARK: Requests

    func get<T: Decodable>(_ path: String, query: [URLQueryItem] = []) async throws -> T {
        try await send("GET", path, query: query, body: nil)
    }

    func post<T: Decodable>(_ path: String, body: some Encodable) async throws -> T {
        try await send("POST", path, query: [], body: try JSONEncoder().encode(body))
    }

    func post<T: Decodable>(_ path: String) async throws -> T {
        try await send("POST", path, query: [], body: nil)
    }

    private struct ErrorBody: Decodable { let error: String }

    private func send<T: Decodable>(_ method: String, _ path: String, query: [URLQueryItem], body: Data?) async throws -> T {
        var components = URLComponents(url: baseURL.appendingPathComponent(path), resolvingAgainstBaseURL: false)
        components?.queryItems = query.isEmpty ? nil : query
        guard let url = components?.url else { throw APIError.offline }

        var request = URLRequest(url: url)
        request.httpMethod = method
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        if let body {
            request.httpBody = body
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }
        let hadToken = token != nil
        if let token { request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization") }

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch {
            #if DEBUG
            print("API request failed: \(method) \(url.absoluteString) -> \(error)")
            #endif
            throw APIError.offline
        }
        guard let http = response as? HTTPURLResponse else { throw APIError.offline }

        switch http.statusCode {
        case 200..<300:
            do {
                return try Self.makeDecoder().decode(T.self, from: data)
            } catch {
                throw APIError.server("Unexpected response from the bookstore.")
            }
        case 401:
            let message = (try? JSONDecoder().decode(ErrorBody.self, from: data))?.error
            if hadToken {
                onUnauthorized?()
                throw APIError.unauthorized
            }
            throw APIError.server(message ?? "Invalid email or password")
        case 429:
            throw APIError.server("Too many attempts. Please wait a moment and try again.")
        case 400..<500:
            let message = (try? JSONDecoder().decode(ErrorBody.self, from: data))?.error
            throw APIError.server(message ?? "Something went wrong with that request.")
        default:
            throw APIError.server("The bookstore is having trouble. Please try again shortly.")
        }
    }
}
