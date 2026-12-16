import Foundation

// MARK: - Catalogue

struct Book: Codable, Identifiable, Hashable {
    let id: Int
    let title: String
    let author: String
    let description: String
    let priceCents: Int
    let rating: Double
    let stock: Int
    let deliveryDays: Int
    let estimatedDelivery: Date
    let coverSymbol: String
    let coverColor: String
    let categoryId: Int
    let category: String
    let brandId: Int
    let brand: String
}

/// `GET /books/{id}` returns a book with a `related` array alongside the book fields.
struct BookDetail: Decodable {
    let book: Book
    let related: [Book]

    private enum CodingKeys: String, CodingKey { case related }

    init(from decoder: Decoder) throws {
        book = try Book(from: decoder)
        related = try decoder.container(keyedBy: CodingKeys.self).decode([Book].self, forKey: .related)
    }
}

struct Named: Codable, Identifiable, Hashable {
    let id: Int
    let name: String
}

// MARK: - Account

struct User: Codable, Hashable {
    let id: String
    let name: String
    let email: String
    let giftPoints: Int
}

struct AuthResponse: Decodable {
    let token: String
    let user: User
}

struct AddressSnapshot: Codable, Hashable {
    let label: String
    let line1: String
    let city: String
    let state: String
    let postalCode: String
    let country: String

    var oneLine: String { "\(line1), \(city), \(state) \(postalCode), \(country)" }
}

struct Address: Codable, Identifiable, Hashable {
    let id: String
    let label: String
    let line1: String
    let city: String
    let state: String
    let postalCode: String
    let country: String

    var oneLine: String { "\(line1), \(city), \(state) \(postalCode), \(country)" }
}

struct AddressInput: Encodable {
    let label: String
    let line1: String
    let city: String
    let state: String
    let postalCode: String
    let country: String
}

// MARK: - Orders

enum PaymentMethod: String, CaseIterable, Identifiable, Codable {
    case card = "CARD"
    case upi = "UPI"
    case netBanking = "NET_BANKING"
    case cashOnDelivery = "COD"

    var id: String { rawValue }

    var label: String {
        switch self {
        case .card: "Credit / Debit card"
        case .upi: "UPI"
        case .netBanking: "Net banking"
        case .cashOnDelivery: "Cash on delivery"
        }
    }

    var symbol: String {
        switch self {
        case .card: "creditcard"
        case .upi: "qrcode"
        case .netBanking: "building.columns"
        case .cashOnDelivery: "banknote"
        }
    }
}

struct OrderItem: Codable, Identifiable, Hashable {
    let bookId: Int
    let title: String
    let author: String
    let coverSymbol: String
    let coverColor: String
    let quantity: Int
    let unitPriceCents: Int
    let estimatedDelivery: Date

    var id: Int { bookId }
}

struct Order: Codable, Identifiable, Hashable {
    let id: String
    let status: String
    let paymentMethod: String
    let subtotalCents: Int
    let pointsRedeemed: Int
    let totalCents: Int
    let shippingAddress: AddressSnapshot
    let createdAt: Date
    let cancelledAt: Date?
    let cancellableUntil: Date
    let canCancel: Bool
    let items: [OrderItem]

    var isCancelled: Bool { status == "CANCELLED" }
    var shortNumber: String { String(id.prefix(8)).uppercased() }
    var latestDelivery: Date? { items.map(\.estimatedDelivery).max() }
}

struct CreateOrderRequest: Encodable {
    struct Line: Encodable {
        let bookId: Int
        let quantity: Int
    }

    let items: [Line]
    let addressId: String
    let paymentMethod: PaymentMethod
    let redeemPoints: Int
}

// MARK: - Basket

struct CartLine: Codable, Identifiable, Hashable {
    let book: Book
    var quantity: Int

    var id: Int { book.id }
    var subtotalCents: Int { book.priceCents * quantity }
}
