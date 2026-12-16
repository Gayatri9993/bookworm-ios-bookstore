import SwiftUI

struct AuthView: View {
    @Environment(SessionStore.self) private var session

    @State private var isRegistering = false
    @State private var name = ""
    @State private var email = ""
    @State private var password = ""
    @State private var isLoading = false
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    VStack(spacing: 8) {
                        Image(systemName: "books.vertical.fill")
                            .font(.system(size: 52))
                            .foregroundStyle(.tint)
                        Text("Bookworm").font(.largeTitle.bold())
                        Text("Your online bookstore").foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .listRowBackground(Color.clear)
                }

                Section {
                    if isRegistering {
                        TextField("Full name", text: $name)
                            .textContentType(.name)
                    }
                    TextField("Email", text: $email)
                        .textContentType(.emailAddress)
                        .keyboardType(.emailAddress)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    SecureField(isRegistering ? "Password (10+ characters)" : "Password", text: $password)
                        .textContentType(isRegistering ? .newPassword : .password)
                }

                if let errorMessage {
                    Section { Text(errorMessage).foregroundStyle(.red).font(.callout) }
                }

                Section {
                    Button(action: submit) {
                        HStack {
                            Spacer()
                            if isLoading { ProgressView() } else { Text(isRegistering ? "Create account" : "Sign in").bold() }
                            Spacer()
                        }
                    }
                    .disabled(isLoading)

                    Button(isRegistering ? "I already have an account" : "New here? Create an account") {
                        isRegistering.toggle()
                        errorMessage = nil
                    }
                    .font(.footnote)
                }
            }
            .navigationTitle(isRegistering ? "Register" : "Welcome")
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    private func submit() {
        errorMessage = nil
        isLoading = true
        Task {
            defer { isLoading = false }
            do {
                if isRegistering {
                    try await session.register(name: name, email: email, password: password)
                } else {
                    try await session.signIn(email: email, password: password)
                }
                password = ""
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }
}
