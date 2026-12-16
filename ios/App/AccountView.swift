import SwiftUI

struct AccountView: View {
    @Environment(SessionStore.self) private var session
    @Environment(CartStore.self) private var cart

    var body: some View {
        List {
            if let user = session.user {
                Section {
                    LabeledContent("Name", value: user.name)
                    LabeledContent("Email", value: user.email)
                    LabeledContent("Gift points", value: "\(user.giftPoints)")
                }
            }
            Section {
                Button("Sign out", role: .destructive) {
                    cart.clear()
                    session.signOut()
                }
            }
        }
        .navigationTitle("Account")
    }
}
