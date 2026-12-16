import SwiftUI

struct ConfirmationView: View {
    let order: Order
    let onDone: () -> Void

    var body: some View {
        VStack(spacing: 20) {
            Spacer()
            Image(systemName: "checkmark.seal.fill")
                .font(.system(size: 72))
                .foregroundStyle(.green)
                .accessibilityHidden(true)
            Text("Thank you! Your purchase is complete.")
                .font(.title2.bold())
                .multilineTextAlignment(.center)
            VStack(spacing: 6) {
                Text("Order #\(order.shortNumber)").font(.headline)
                Text("Total paid: \(Money.format(cents: order.totalCents))")
                if let date = order.latestDelivery {
                    Text("Estimated delivery by \(date.shortDate)")
                }
                Text("Delivering to \(order.shippingAddress.oneLine)")
                    .font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.center)
                Text("You can cancel this order until \(order.cancellableUntil.formatted(date: .abbreviated, time: .shortened)).")
                    .font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.center)
            }
            Spacer()
            Button(action: onDone) { Text("Continue shopping").frame(maxWidth: .infinity) }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
        }
        .padding()
        .sensoryFeedback(.success, trigger: order.id)
    }
}
