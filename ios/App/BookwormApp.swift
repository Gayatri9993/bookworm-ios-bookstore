import SwiftUI

@main
struct BookwormApp: App {
    @State private var session: SessionStore
    @State private var cart = CartStore()

    init() {
        let api = APIClient(baseURL: AppConfig.apiBaseURL)
        _session = State(initialValue: SessionStore(api: api))
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(session)
                .environment(cart)
        }
    }
}

struct RootView: View {
    @Environment(SessionStore.self) private var session
    @Environment(CartStore.self) private var cart

    var body: some View {
        if session.isSignedIn {
            TabView {
                NavigationStack { HomeView() }
                    .tabItem { Label("Home", systemImage: "house") }
                NavigationStack { CatalogueView() }
                    .tabItem { Label("Browse", systemImage: "books.vertical") }
                NavigationStack { CartView() }
                    .tabItem { Label("Basket", systemImage: "cart") }
                    .badge(cart.count)
                NavigationStack { OrdersView() }
                    .tabItem { Label("Orders", systemImage: "shippingbox") }
                NavigationStack { AccountView() }
                    .tabItem { Label("Account", systemImage: "person.circle") }
            }
        } else {
            AuthView()
        }
    }
}
