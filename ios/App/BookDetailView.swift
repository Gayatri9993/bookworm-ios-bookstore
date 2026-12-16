import SwiftUI

struct BookDetailView: View {
    let bookId: Int

    @Environment(SessionStore.self) private var session
    @Environment(CartStore.self) private var cart

    @State private var detail: BookDetail?
    @State private var errorMessage: String?
    @State private var justAdded = false

    var body: some View {
        ScrollView {
            if let detail {
                content(detail)
            } else if let errorMessage {
                ErrorBanner(message: errorMessage) { Task { await load() } }
            } else {
                ProgressView().padding(.top, 80)
            }
        }
        .navigationTitle(detail?.book.title ?? "Book")
        .navigationBarTitleDisplayMode(.inline)
        .bookDestination()
        .task(id: bookId) { await load() }
    }

    private func content(_ detail: BookDetail) -> some View {
        let book = detail.book
        return VStack(alignment: .leading, spacing: 20) {
            HStack(alignment: .top, spacing: 16) {
                BookCover(symbol: book.coverSymbol, colorName: book.coverColor, size: 120)
                VStack(alignment: .leading, spacing: 6) {
                    Text(book.title).font(.title2.bold())
                    Text("by \(book.author)").foregroundStyle(.secondary)
                    Text(book.brand).font(.caption).foregroundStyle(.secondary)
                    RatingView(rating: book.rating)
                    Text(Money.format(cents: book.priceCents)).font(.title.bold()).padding(.top, 4)
                }
            }
            .padding(.horizontal)

            Label {
                Text(book.stock > 0 ? "Estimated delivery by \(book.estimatedDelivery.shortDate)" : "Out of stock")
            } icon: {
                Image(systemName: book.stock > 0 ? "truck.box" : "xmark.circle")
            }
            .foregroundStyle(book.stock > 0 ? Color.green : Color.red)
            .padding(.horizontal)

            Text(book.description).padding(.horizontal)

            Button {
                cart.add(book)
                justAdded = true
            } label: {
                Label(justAdded ? "Added to basket" : "Add to basket", systemImage: justAdded ? "checkmark" : "cart.badge.plus")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .disabled(book.stock == 0 || cart.quantity(of: book) >= min(CartStore.maxPerBook, book.stock))
            .padding(.horizontal)
            .sensoryFeedback(.success, trigger: justAdded)

            BookShelf(title: "Related books", books: detail.related)
        }
        .padding(.vertical)
    }

    private func load() async {
        errorMessage = nil
        justAdded = false
        do {
            detail = try await session.api.get("books/\(bookId)")
        } catch is CancellationError {
            return
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
