import SwiftUI

extension Color {
    static func cover(_ name: String) -> Color {
        switch name {
        case "orange": .orange
        case "indigo": .indigo
        case "teal": .teal
        case "blue": .blue
        case "purple": .purple
        case "red": .red
        case "green": .green
        default: .gray
        }
    }
}

struct BookCover: View {
    let symbol: String
    let colorName: String
    var size: CGFloat = 90

    var body: some View {
        RoundedRectangle(cornerRadius: 10)
            .fill(Color.cover(colorName).gradient)
            .frame(width: size, height: size * 1.4)
            .overlay {
                Image(systemName: symbol)
                    .font(.system(size: size * 0.4))
                    .foregroundStyle(.white)
            }
            .accessibilityHidden(true)
    }
}

struct RatingView: View {
    let rating: Double

    var body: some View {
        Label(String(format: "%.1f", rating), systemImage: "star.fill")
            .font(.caption)
            .foregroundStyle(.orange)
            .accessibilityLabel("Rated \(String(format: "%.1f", rating)) out of 5")
    }
}

/// Compact tile used in horizontal shelves and grids.
struct BookCard: View {
    let book: Book

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            BookCover(symbol: book.coverSymbol, colorName: book.coverColor, size: 100)
            Text(book.title).font(.subheadline.weight(.semibold)).lineLimit(2)
            Text(book.author).font(.caption).foregroundStyle(.secondary).lineLimit(1)
            HStack {
                Text(Money.format(cents: book.priceCents)).font(.subheadline)
                Spacer(minLength: 4)
                RatingView(rating: book.rating)
            }
        }
        .frame(width: 140, alignment: .leading)
    }
}

struct BookShelf: View {
    let title: String
    let books: [Book]

    var body: some View {
        if !books.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                Text(title).font(.title3.bold()).padding(.horizontal)
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(alignment: .top, spacing: 14) {
                        ForEach(books) { book in
                            NavigationLink(value: book) { BookCard(book: book) }
                                .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal)
                }
            }
        }
    }
}

struct ErrorBanner: View {
    let message: String
    var retry: (() -> Void)?

    var body: some View {
        ContentUnavailableView {
            Label("Something went wrong", systemImage: "wifi.exclamationmark")
        } description: {
            Text(message)
        } actions: {
            if let retry { Button("Try again", action: retry).buttonStyle(.borderedProminent) }
        }
    }
}

extension View {
    /// Pushes book details for any `Book` value inside a NavigationStack.
    func bookDestination() -> some View {
        navigationDestination(for: Book.self) { BookDetailView(bookId: $0.id) }
    }
}

extension Date {
    var shortDate: String { formatted(date: .abbreviated, time: .omitted) }
}
