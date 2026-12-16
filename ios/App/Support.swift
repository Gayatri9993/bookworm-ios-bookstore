import Foundation

enum AppConfig {
    /// Set in Info.plist (`API_BASE_URL`). Defaults to the local API on loopback.
    static let apiBaseURL: URL = {
        if let value = Bundle.main.object(forInfoDictionaryKey: "API_BASE_URL") as? String,
           let url = URL(string: value) {
            return url
        }
        return URL(string: "http://127.0.0.1:3000/api/v1")!
    }()
}

enum Money {
    static func format(cents: Int) -> String {
        (Decimal(cents) / 100).formatted(.currency(code: "USD").locale(Locale(identifier: "en_US")))
    }
}
