import Foundation
import Observation

@Observable
@MainActor
final class SessionStore {
    private(set) var user: User?
    private(set) var isSignedIn: Bool

    @ObservationIgnored let api: APIClient

    init(api: APIClient) {
        self.api = api
        api.token = Keychain.readToken()
        isSignedIn = api.token != nil
        api.onUnauthorized = { [weak self] in self?.signOut() }
        if isSignedIn { Task { await refresh() } }
    }

    static func isValidEmail(_ email: String) -> Bool {
        email.range(of: #"^[A-Z0-9a-z._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$"#, options: .regularExpression) != nil
    }

    /// Returns a validation message, or nil when the input is acceptable.
    static func validate(name: String?, email: String, password: String) -> String? {
        if let name, !(1...60).contains(name.trimmingCharacters(in: .whitespacesAndNewlines).count) {
            return "Enter your name (up to 60 characters)."
        }
        guard email.count <= 100, isValidEmail(email) else { return "Enter a valid email address." }
        if name != nil {
            guard (10...72).contains(password.count) else { return "Use a password of 10 to 72 characters." }
        } else if password.isEmpty {
            return "Enter your password."
        }
        return nil
    }

    func signIn(email: String, password: String) async throws {
        let email = email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if let problem = Self.validate(name: nil, email: email, password: password) { throw APIError.server(problem) }
        struct Body: Encodable { let email: String; let password: String }
        let response: AuthResponse = try await api.post("auth/login", body: Body(email: email, password: password))
        establish(response)
    }

    func register(name: String, email: String, password: String) async throws {
        let name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let email = email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if let problem = Self.validate(name: name, email: email, password: password) { throw APIError.server(problem) }
        struct Body: Encodable { let name: String; let email: String; let password: String }
        let response: AuthResponse = try await api.post("auth/register", body: Body(name: name, email: email, password: password))
        establish(response)
    }

    func refresh() async {
        guard isSignedIn else { return }
        if let me: User = try? await api.get("me") { user = me }
    }

    func signOut() {
        Keychain.deleteToken()
        api.token = nil
        user = nil
        isSignedIn = false
    }

    private func establish(_ response: AuthResponse) {
        Keychain.saveToken(response.token)
        api.token = response.token
        user = response.user
        isSignedIn = true
    }
}

@Observable
@MainActor
final class CartStore {
    static let maxPerBook = 10
    private static let storageKey = "bookworm.cart"

    private(set) var lines: [CartLine] = []

    @ObservationIgnored private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let data = defaults.data(forKey: Self.storageKey),
           let saved = try? Self.decoder.decode([CartLine].self, from: data) {
            lines = saved
        }
    }

    var count: Int { lines.reduce(0) { $0 + $1.quantity } }
    var subtotalCents: Int { lines.reduce(0) { $0 + $1.subtotalCents } }
    var isEmpty: Bool { lines.isEmpty }

    func quantity(of book: Book) -> Int { lines.first { $0.id == book.id }?.quantity ?? 0 }

    func add(_ book: Book, quantity: Int = 1) {
        let limit = min(Self.maxPerBook, book.stock)
        guard limit > 0, quantity > 0 else { return }
        if let i = lines.firstIndex(where: { $0.id == book.id }) {
            lines[i].quantity = min(lines[i].quantity + quantity, limit)
        } else {
            lines.append(CartLine(book: book, quantity: min(quantity, limit)))
        }
        save()
    }

    func setQuantity(_ quantity: Int, for bookId: Int) {
        guard let i = lines.firstIndex(where: { $0.id == bookId }) else { return }
        if quantity <= 0 {
            lines.remove(at: i)
        } else {
            lines[i].quantity = min(quantity, min(Self.maxPerBook, lines[i].book.stock))
        }
        save()
    }

    func remove(_ bookId: Int) { setQuantity(0, for: bookId) }

    func clear() {
        lines.removeAll()
        save()
    }

    // Dates are stored as ISO 8601 locally; this is separate from the API decoder.
    private static let encoder: JSONEncoder = {
        let e = JSONEncoder()
        e.dateEncodingStrategy = .iso8601
        return e
    }()

    private static let decoder: JSONDecoder = {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .iso8601
        return d
    }()

    private func save() {
        if let data = try? Self.encoder.encode(lines) { defaults.set(data, forKey: Self.storageKey) }
    }
}
