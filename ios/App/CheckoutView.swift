import SwiftUI

struct CheckoutView: View {
    let onPlaced: (Order) -> Void

    @Environment(SessionStore.self) private var session
    @Environment(CartStore.self) private var cart

    @State private var addresses: [Address] = []
    @State private var selectedAddressId: String?
    @State private var paymentMethod: PaymentMethod = .card
    @State private var redeemPoints = false
    @State private var showAddAddress = false
    @State private var isLoading = true
    @State private var isPaying = false
    @State private var errorMessage: String?

    private var balance: Int { session.user?.giftPoints ?? 0 }
    private var pointsToUse: Int { redeemPoints ? min(balance, cart.subtotalCents) : 0 }
    private var totalCents: Int { cart.subtotalCents - pointsToUse }

    var body: some View {
        Form {
            Section("Delivery address") {
                if isLoading {
                    ProgressView()
                } else {
                    ForEach(addresses) { address in
                        Button { selectedAddressId = address.id } label: {
                            HStack {
                                VStack(alignment: .leading) {
                                    Text(address.label).bold()
                                    Text(address.oneLine).font(.caption).foregroundStyle(.secondary)
                                }
                                Spacer()
                                if selectedAddressId == address.id { Image(systemName: "checkmark.circle.fill").foregroundStyle(.tint) }
                            }
                        }
                        .foregroundStyle(.primary)
                    }
                    Button("Add a new address", systemImage: "plus") { showAddAddress = true }
                }
            }

            Section("Gift points") {
                Toggle(isOn: $redeemPoints) {
                    VStack(alignment: .leading) {
                        Text("Redeem gift points")
                        Text("\(balance) available · 1 point = \(Money.format(cents: 1))")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }
                .disabled(balance == 0)
            }

            Section("Payment method") {
                ForEach(PaymentMethod.allCases) { method in
                    Button { paymentMethod = method } label: {
                        HStack {
                            Label(method.label, systemImage: method.symbol)
                            Spacer()
                            if paymentMethod == method { Image(systemName: "checkmark.circle.fill").foregroundStyle(.tint) }
                        }
                    }
                    .foregroundStyle(.primary)
                }
                Text("This is a demo store: no real payment is taken and no card details are collected.")
                    .font(.caption).foregroundStyle(.secondary)
            }

            Section("Order summary") {
                row("Subtotal", Money.format(cents: cart.subtotalCents))
                if pointsToUse > 0 { row("Gift points", "−" + Money.format(cents: pointsToUse)) }
                row("Total", Money.format(cents: totalCents), bold: true)
            }

            if let errorMessage {
                Section { Text(errorMessage).foregroundStyle(.red) }
            }

            Section {
                Button(action: pay) {
                    HStack {
                        Spacer()
                        if isPaying { ProgressView() } else { Text("Pay \(Money.format(cents: totalCents))").bold() }
                        Spacer()
                    }
                }
                .disabled(isPaying || selectedAddressId == nil)
            }
        }
        .navigationTitle("Checkout")
        .navigationBarTitleDisplayMode(.inline)
        .task { await loadAddresses() }
        .sheet(isPresented: $showAddAddress) {
            AddAddressView { address in
                addresses.append(address)
                selectedAddressId = address.id
            }
        }
    }

    private func row(_ title: String, _ value: String, bold: Bool = false) -> some View {
        HStack {
            Text(title)
            Spacer()
            Text(value).fontWeight(bold ? .bold : .regular)
        }
    }

    private func loadAddresses() async {
        do {
            addresses = try await session.api.get("addresses")
            if selectedAddressId == nil { selectedAddressId = addresses.first?.id }
        } catch {
            errorMessage = error.localizedDescription
        }
        isLoading = false
    }

    private func pay() {
        guard let addressId = selectedAddressId else { return }
        errorMessage = nil
        isPaying = true
        let request = CreateOrderRequest(
            items: cart.lines.map { .init(bookId: $0.id, quantity: $0.quantity) },
            addressId: addressId,
            paymentMethod: paymentMethod,
            redeemPoints: pointsToUse)
        Task {
            defer { isPaying = false }
            do {
                let order: Order = try await session.api.post("orders", body: request)
                cart.clear()
                await session.refresh()
                onPlaced(order)
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }
}

struct AddAddressView: View {
    let onAdded: (Address) -> Void

    @Environment(SessionStore.self) private var session
    @Environment(\.dismiss) private var dismiss

    @State private var label = "Home"
    @State private var line1 = ""
    @State private var city = ""
    @State private var state = ""
    @State private var postalCode = ""
    @State private var country = ""
    @State private var isSaving = false
    @State private var errorMessage: String?

    private var isValid: Bool {
        [label, line1, city, state, postalCode, country]
            .allSatisfy { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Label (e.g. Home)", text: $label)
                    TextField("Street address", text: $line1).textContentType(.streetAddressLine1)
                    TextField("City", text: $city).textContentType(.addressCity)
                    TextField("State", text: $state).textContentType(.addressState)
                    TextField("Postal code", text: $postalCode).textContentType(.postalCode)
                    TextField("Country", text: $country).textContentType(.countryName)
                }
                if let errorMessage { Section { Text(errorMessage).foregroundStyle(.red) } }
            }
            .navigationTitle("New address")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    if isSaving { ProgressView() } else { Button("Save", action: save).disabled(!isValid) }
                }
            }
        }
    }

    private func save() {
        isSaving = true
        errorMessage = nil
        let input = AddressInput(
            label: label.trimmingCharacters(in: .whitespacesAndNewlines),
            line1: line1.trimmingCharacters(in: .whitespacesAndNewlines),
            city: city.trimmingCharacters(in: .whitespacesAndNewlines),
            state: state.trimmingCharacters(in: .whitespacesAndNewlines),
            postalCode: postalCode.trimmingCharacters(in: .whitespacesAndNewlines),
            country: country.trimmingCharacters(in: .whitespacesAndNewlines))
        Task {
            defer { isSaving = false }
            do {
                let address: Address = try await session.api.post("addresses", body: input)
                onAdded(address)
                dismiss()
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }
}
