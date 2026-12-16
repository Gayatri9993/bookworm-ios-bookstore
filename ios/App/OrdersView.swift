import SwiftUI

struct OrdersView: View {
    @Environment(SessionStore.self) private var session

    @State private var orders: [Order] = []
    @State private var isLoading = true
    @State private var errorMessage: String?

    var body: some View {
        Group {
            if isLoading {
                ProgressView()
            } else if let errorMessage {
                ErrorBanner(message: errorMessage) { Task { await load() } }
            } else if orders.isEmpty {
                ContentUnavailableView("No orders yet", systemImage: "shippingbox",
                                       description: Text("Your purchases will appear here."))
            } else {
                List(orders) { order in
                    NavigationLink(value: order) { OrderRow(order: order) }
                }
            }
        }
        .navigationTitle("Orders")
        .navigationDestination(for: Order.self) { order in
            OrderDetailView(order: order) { updated in
                if let i = orders.firstIndex(where: { $0.id == updated.id }) { orders[i] = updated }
            }
        }
        .task { await load() }
        .refreshable { await load() }
    }

    private func load() async {
        errorMessage = nil
        do {
            orders = try await session.api.get("orders")
        } catch is CancellationError {
            return
        } catch {
            errorMessage = error.localizedDescription
        }
        isLoading = false
    }
}

private struct OrderRow: View {
    let order: Order

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text("Order #\(order.shortNumber)").font(.headline)
                Spacer()
                Text(order.isCancelled ? "Cancelled" : "Placed")
                    .font(.caption.bold())
                    .foregroundStyle(order.isCancelled ? .red : .green)
            }
            Text(order.createdAt.shortDate).font(.caption).foregroundStyle(.secondary)
            Text("\(order.items.count) item(s) · \(Money.format(cents: order.totalCents))").font(.subheadline)
        }
    }
}

struct OrderDetailView: View {
    @State var order: Order
    let onChange: (Order) -> Void

    @Environment(SessionStore.self) private var session
    @Environment(CartStore.self) private var cart

    @State private var showCancelConfirm = false
    @State private var isCancelling = false
    @State private var errorMessage: String?
    @State private var addedAgain = false

    var body: some View {
        List {
            Section("Items") {
                ForEach(order.items) { item in
                    HStack(spacing: 12) {
                        BookCover(symbol: item.coverSymbol, colorName: item.coverColor, size: 36)
                        VStack(alignment: .leading) {
                            Text(item.title).font(.subheadline.weight(.semibold))
                            Text("\(item.quantity) × \(Money.format(cents: item.unitPriceCents))")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }
            }
            Section("Summary") {
                LabeledContent("Status", value: order.isCancelled ? "Cancelled" : "Placed")
                LabeledContent("Placed on", value: order.createdAt.formatted(date: .abbreviated, time: .shortened))
                LabeledContent("Subtotal", value: Money.format(cents: order.subtotalCents))
                if order.pointsRedeemed > 0 {
                    LabeledContent("Gift points used", value: "\(order.pointsRedeemed)")
                }
                LabeledContent("Total", value: Money.format(cents: order.totalCents))
                LabeledContent("Ship to", value: order.shippingAddress.oneLine)
            }

            if let errorMessage { Section { Text(errorMessage).foregroundStyle(.red) } }

            Section {
                Button(addedAgain ? "Added to basket" : "Buy it again", systemImage: addedAgain ? "checkmark" : "arrow.clockwise") {
                    Task { await buyAgain() }
                }
                if order.canCancel {
                    Button("Cancel order", role: .destructive) { showCancelConfirm = true }
                        .disabled(isCancelling)
                    Text("Free cancellation until \(order.cancellableUntil.formatted(date: .abbreviated, time: .shortened)).")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
        }
        .navigationTitle("Order #\(order.shortNumber)")
        .navigationBarTitleDisplayMode(.inline)
        .confirmationDialog("Cancel this order?", isPresented: $showCancelConfirm, titleVisibility: .visible) {
            Button("Cancel order", role: .destructive) { Task { await cancel() } }
            Button("Keep order", role: .cancel) {}
        } message: {
            Text("Redeemed gift points will be refunded.")
        }
    }

    private func cancel() async {
        isCancelling = true
        errorMessage = nil
        defer { isCancelling = false }
        do {
            order = try await session.api.post("orders/\(order.id)/cancel")
            onChange(order)
            await session.refresh()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    /// Fetches current book data (price, stock) so the basket never holds stale prices.
    private func buyAgain() async {
        errorMessage = nil
        do {
            for item in order.items {
                let detail: BookDetail = try await session.api.get("books/\(item.bookId)")
                cart.add(detail.book, quantity: item.quantity)
            }
            addedAgain = true
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
