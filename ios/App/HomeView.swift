import SwiftUI

struct HomeView: View {
    @Environment(SessionStore.self) private var session

    @State private var featured: [Book] = []
    @State private var recommended: [Book] = []
    @State private var recentOrders: [Order] = []
    @State private var isLoading = true
    @State private var errorMessage: String?

    private var buyAgain: [OrderItem] {
        var seen = Set<Int>()
        return recentOrders.filter { !$0.isCancelled }.flatMap(\.items).filter { seen.insert($0.bookId).inserted }
    }

    var body: some View {
        ScrollView {
            if isLoading {
                ProgressView().padding(.top, 80)
            } else if let errorMessage {
                ErrorBanner(message: errorMessage) { Task { await load() } }
            } else {
                VStack(alignment: .leading, spacing: 24) {
                    Text("Hello, \(session.user?.name.split(separator: " ").first.map(String.init) ?? "reader")")
                        .font(.largeTitle.bold())
                        .padding(.horizontal)

                    if let points = session.user?.giftPoints {
                        Label("\(points) gift points available", systemImage: "gift")
                            .padding(10)
                            .background(.tint.opacity(0.12), in: Capsule())
                            .padding(.horizontal)
                    }

                    if !buyAgain.isEmpty { buyAgainShelf }
                    BookShelf(title: recommended.isEmpty ? "Featured" : "Recommended for you",
                              books: recommended.isEmpty ? featured : recommended)
                    BookShelf(title: "Top rated", books: featured.sorted { $0.rating > $1.rating }.prefix(8).map { $0 })
                }
                .padding(.vertical)
            }
        }
        .navigationTitle("Bookworm")
        .bookDestination()
        .navigationDestination(for: BookRef.self) { BookDetailView(bookId: $0.id) }
        .refreshable { await load() }
        .task { await load() }
    }

    private var buyAgainShelf: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Buy it again").font(.title3.bold()).padding(.horizontal)
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 14) {
                    ForEach(buyAgain.prefix(8)) { item in
                        NavigationLink(value: BookRef(id: item.bookId)) {
                            VStack(alignment: .leading, spacing: 6) {
                                BookCover(symbol: item.coverSymbol, colorName: item.coverColor, size: 80)
                                Text(item.title).font(.caption.weight(.semibold)).lineLimit(2)
                            }
                            .frame(width: 110, alignment: .leading)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal)
            }
        }
    }

    private func load() async {
        errorMessage = nil
        do {
            async let all: [Book] = session.api.get("books")
            async let recs: [Book] = session.api.get("books/recommendations")
            async let orders: [Order] = session.api.get("orders")
            featured = try await all
            recommended = try await recs
            recentOrders = try await orders
            await session.refresh()
        } catch is CancellationError {
            return
        } catch {
            errorMessage = error.localizedDescription
        }
        isLoading = false
    }
}

/// Lightweight navigation value for "buy again" tiles, which only know the book id.
struct BookRef: Hashable { let id: Int }
