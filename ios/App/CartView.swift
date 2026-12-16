import SwiftUI

struct CartView: View {
    @Environment(CartStore.self) private var cart

    @State private var showCheckout = false
    @State private var placedOrder: Order?

    var body: some View {
        Group {
            if cart.isEmpty {
                ContentUnavailableView("Your basket is empty", systemImage: "cart",
                                       description: Text("Browse the catalogue and add a few books."))
            } else {
                List {
                    Section {
                        ForEach(cart.lines) { line in CartRow(line: line) }
                            .onDelete { offsets in
                                for i in offsets { cart.remove(cart.lines[i].id) }
                            }
                    }
                    Section {
                        HStack {
                            Text("Subtotal (\(cart.count) items)")
                            Spacer()
                            Text(Money.format(cents: cart.subtotalCents)).bold()
                        }
                    }
                }
                .safeAreaInset(edge: .bottom) {
                    Button { showCheckout = true } label: {
                        Text("Proceed to checkout").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .padding()
                    .background(.bar)
                }
            }
        }
        .navigationTitle("Basket")
        .navigationDestination(isPresented: $showCheckout) {
            CheckoutView { order in
                showCheckout = false
                placedOrder = order
            }
        }
        .fullScreenCover(item: $placedOrder) { order in
            ConfirmationView(order: order) { placedOrder = nil }
        }
    }
}

private struct CartRow: View {
    @Environment(CartStore.self) private var cart
    let line: CartLine

    var body: some View {
        HStack(spacing: 12) {
            BookCover(symbol: line.book.coverSymbol, colorName: line.book.coverColor, size: 44)
            VStack(alignment: .leading, spacing: 4) {
                Text(line.book.title).font(.subheadline.weight(.semibold)).lineLimit(2)
                Text(Money.format(cents: line.book.priceCents)).font(.caption).foregroundStyle(.secondary)
                Text("Arrives by \(line.book.estimatedDelivery.shortDate)").font(.caption2).foregroundStyle(.green)
            }
            Spacer()
            Stepper(value: Binding(get: { line.quantity }, set: { cart.setQuantity($0, for: line.id) }),
                    in: 0...min(CartStore.maxPerBook, line.book.stock)) {
                Text("\(line.quantity)").monospacedDigit().frame(minWidth: 20)
            }
            .fixedSize()
            .accessibilityLabel("Quantity of \(line.book.title)")
        }
    }
}
