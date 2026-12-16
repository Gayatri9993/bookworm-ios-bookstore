import XCTest
@testable import Bookworm

private func makeBook(id: Int = 1, price: Int = 1000, stock: Int = 20) -> Book {
    Book(id: id, title: "Book \(id)", author: "Author", description: "Desc", priceCents: price, rating: 4.5,
         stock: stock, deliveryDays: 3, estimatedDelivery: Date(timeIntervalSince1970: 1_800_000_000),
         coverSymbol: "book", coverColor: "blue", categoryId: 1, category: "Fiction", brandId: 1, brand: "Brand")
}

@MainActor
final class CartStoreTests: XCTestCase {
    private func makeStore() -> CartStore {
        let defaults = UserDefaults(suiteName: "CartStoreTests-\(UUID().uuidString)")!
        return CartStore(defaults: defaults)
    }

    func testAddAccumulatesQuantityAndSubtotal() {
        let cart = makeStore()
        cart.add(makeBook(id: 1, price: 1000))
        cart.add(makeBook(id: 1, price: 1000))
        cart.add(makeBook(id: 2, price: 500))
        XCTAssertEqual(cart.count, 3)
        XCTAssertEqual(cart.subtotalCents, 2500)
        XCTAssertEqual(cart.lines.count, 2)
    }

    func testQuantityIsCappedAtTenAndStock() {
        let cart = makeStore()
        cart.add(makeBook(id: 1, stock: 50), quantity: 25)
        XCTAssertEqual(cart.quantity(of: makeBook(id: 1)), 10)
        cart.add(makeBook(id: 2, stock: 3), quantity: 8)
        XCTAssertEqual(cart.quantity(of: makeBook(id: 2)), 3)
    }

    func testOutOfStockBookIsNotAdded() {
        let cart = makeStore()
        cart.add(makeBook(stock: 0))
        XCTAssertTrue(cart.isEmpty)
    }

    func testSettingQuantityToZeroRemovesLine() {
        let cart = makeStore()
        cart.add(makeBook(id: 1))
        cart.setQuantity(0, for: 1)
        XCTAssertTrue(cart.isEmpty)
    }

    func testCartPersistsAcrossInstances() {
        let defaults = UserDefaults(suiteName: "CartStoreTests-\(UUID().uuidString)")!
        let first = CartStore(defaults: defaults)
        first.add(makeBook(id: 7), quantity: 2)
        let second = CartStore(defaults: defaults)
        XCTAssertEqual(second.quantity(of: makeBook(id: 7)), 2)
    }
}

final class ValidationTests: XCTestCase {
    @MainActor
    func testEmailValidation() {
        XCTAssertTrue(SessionStore.isValidEmail("reader@example.com"))
        XCTAssertFalse(SessionStore.isValidEmail("reader@"))
        XCTAssertFalse(SessionStore.isValidEmail("no-at-sign.com"))
    }

    @MainActor
    func testRegistrationRequiresLongPassword() {
        XCTAssertNotNil(SessionStore.validate(name: "Asha", email: "a@b.co", password: "short"))
        XCTAssertNil(SessionStore.validate(name: "Asha", email: "a@b.co", password: "long-enough-password"))
    }

    @MainActor
    func testLoginRequiresPassword() {
        XCTAssertNotNil(SessionStore.validate(name: nil, email: "a@b.co", password: ""))
        XCTAssertNil(SessionStore.validate(name: nil, email: "a@b.co", password: "x"))
    }

    func testMoneyFormatting() {
        XCTAssertEqual(Money.format(cents: 2999), "$29.99")
        XCTAssertEqual(Money.format(cents: 5), "$0.05")
    }
}

@MainActor
final class DecodingTests: XCTestCase {
    func testDecodesBookDetailWithRelatedAndMillisecondDates() throws {
        let json = """
        {"id":1,"title":"T","author":"A","description":"D","priceCents":1000,"rating":4.5,"stock":5,
         "deliveryDays":3,"estimatedDelivery":"2026-01-02T03:04:05.678Z","coverSymbol":"book","coverColor":"blue",
         "categoryId":1,"category":"Fiction","brandId":2,"brand":"B",
         "related":[{"id":2,"title":"R","author":"A","description":"D","priceCents":900,"rating":4.0,"stock":1,
         "deliveryDays":2,"estimatedDelivery":"2026-01-02T03:04:05.000Z","coverSymbol":"book","coverColor":"red",
         "categoryId":1,"category":"Fiction","brandId":2,"brand":"B"}]}
        """
        let detail = try APIClient.makeDecoder().decode(BookDetail.self, from: Data(json.utf8))
        XCTAssertEqual(detail.book.id, 1)
        XCTAssertEqual(detail.related.map(\.id), [2])
    }

    func testDecodesOrderWithNullCancelledAt() throws {
        let json = """
        {"id":"0b2f6f6e-1111-2222-3333-444455556666","status":"PLACED","paymentMethod":"CARD","subtotalCents":2000,
         "pointsRedeemed":0,"totalCents":2000,
         "shippingAddress":{"label":"Home","line1":"1 Main St","city":"Pune","state":"MH","postalCode":"411001","country":"India"},
         "createdAt":"2026-01-02T03:04:05.000Z","cancelledAt":null,"cancellableUntil":"2026-01-04T03:04:05.000Z",
         "canCancel":true,"items":[]}
        """
        let order = try APIClient.makeDecoder().decode(Order.self, from: Data(json.utf8))
        XCTAssertNil(order.cancelledAt)
        XCTAssertEqual(order.shortNumber, "0B2F6F6E")
    }
}
