import SwiftUI

struct CatalogueView: View {
    @Environment(SessionStore.self) private var session

    @State private var categories: [Named] = []
    @State private var brands: [Named] = []
    @State private var books: [Book] = []
    @State private var categoryId: Int?
    @State private var brandId: Int?
    @State private var searchText = ""
    @State private var isLoading = true
    @State private var errorMessage: String?

    private let columns = [GridItem(.adaptive(minimum: 150), spacing: 16, alignment: .top)]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                chipRow(title: "Categories", items: categories, selection: $categoryId)
                chipRow(title: "Brands", items: brands, selection: $brandId)

                if isLoading {
                    ProgressView().frame(maxWidth: .infinity).padding(.top, 60)
                } else if let errorMessage {
                    ErrorBanner(message: errorMessage) { Task { await loadBooks() } }
                } else if books.isEmpty {
                    ContentUnavailableView("No books found", systemImage: "magnifyingglass",
                                           description: Text("Try a different category, brand or search."))
                } else {
                    LazyVGrid(columns: columns, spacing: 20) {
                        ForEach(books) { book in
                            NavigationLink(value: book) { BookCard(book: book) }.buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal)
                }
            }
            .padding(.vertical)
        }
        .navigationTitle("Browse")
        .searchable(text: $searchText, prompt: "Title or author")
        .bookDestination()
        .task { await loadFilters() }
        .task(id: Filter(category: categoryId, brand: brandId, query: searchText)) {
            // Debounce typing; the task is cancelled when the filter changes.
            try? await Task.sleep(for: .milliseconds(300))
            guard !Task.isCancelled else { return }
            await loadBooks()
        }
    }

    private struct Filter: Equatable {
        let category: Int?
        let brand: Int?
        let query: String
    }

    private func chipRow(title: String, items: [Named], selection: Binding<Int?>) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.footnote.weight(.semibold)).foregroundStyle(.secondary).padding(.horizontal)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack {
                    chip("All", isSelected: selection.wrappedValue == nil) { selection.wrappedValue = nil }
                    ForEach(items) { item in
                        chip(item.name, isSelected: selection.wrappedValue == item.id) { selection.wrappedValue = item.id }
                    }
                }
                .padding(.horizontal)
            }
        }
    }

    private func chip(_ label: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(label)
                .font(.subheadline)
                .padding(.horizontal, 12).padding(.vertical, 6)
                .background(isSelected ? Color.accentColor : Color.secondary.opacity(0.15), in: Capsule())
                .foregroundStyle(isSelected ? Color.white : Color.primary)
        }
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func loadFilters() async {
        do {
            async let c: [Named] = session.api.get("categories")
            async let b: [Named] = session.api.get("brands")
            categories = try await c
            brands = try await b
        } catch {
            // Filters are optional; the book list surfaces connectivity problems.
        }
    }

    private func loadBooks() async {
        errorMessage = nil
        var query: [URLQueryItem] = []
        if let categoryId { query.append(.init(name: "category", value: String(categoryId))) }
        if let brandId { query.append(.init(name: "brand", value: String(brandId))) }
        let trimmed = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty { query.append(.init(name: "q", value: String(trimmed.prefix(100)))) }
        do {
            books = try await session.api.get("books", query: query)
        } catch is CancellationError {
            return
        } catch {
            errorMessage = error.localizedDescription
        }
        isLoading = false
    }
}
