import SwiftUI

/// Shown when a free user tries to add a habit past the free limit (and from Settings).
struct PaywallView: View {
    @EnvironmentObject var store: HabitStore
    @EnvironmentObject var purchases: Purchases
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack {
            Paper.color.ignoresSafeArea()
            ScrollView {
                VStack(spacing: 18) {
                    HStack {
                        Spacer()
                        Button { dismiss() } label: {
                            Image(systemName: "xmark")
                                .font(.system(size: 16, weight: .heavy))
                                .foregroundStyle(Ink.text)
                                .frame(width: 44, height: 44)
                                .background(Circle().fill(Card.color))
                                .overlay(Circle().stroke(Ink.color, lineWidth: 2.5))
                        }
                        .buttonStyle(BouncyButtonStyle())
                        .accessibilityLabel("Close")
                    }

                    // The user's own buddies, with an empty spot waiting for a friend.
                    HStack(spacing: -10) {
                        ForEach(Array(store.habits.prefix(Purchases.freeHabitLimit).enumerated()), id: \.offset) { _, h in
                            BlobMascot(progress: 0.8, color: h.color, kind: h.kind, size: 70, animated: false)
                        }
                        ZStack {
                            Circle()
                                .stroke(Ink.text.opacity(0.35), style: StrokeStyle(lineWidth: 2.5, dash: [6, 5]))
                                .frame(width: 62, height: 62)
                            Image(systemName: "plus")
                                .font(.system(size: 22, weight: .heavy))
                                .foregroundStyle(Ink.text.opacity(0.45))
                        }
                        .padding(.leading, 18)
                    }
                    .accessibilityHidden(true)

                    VStack(spacing: 8) {
                        if !purchases.isUnlocked {
                            Text(Purchases.spotsUsed(store.habits.count))
                                .font(.cartoon(13, .bold))
                                .foregroundStyle(Ink.text)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 5)
                                .background(Capsule().fill(HabitColor.sunny.light))
                                .overlay(Capsule().stroke(Ink.color, lineWidth: 2))
                        }
                        Text(purchases.isUnlocked ? "You've got Blobby Unlimited" : "Room for more buddies?")
                            .font(.cartoon(28))
                            .foregroundStyle(Ink.text)
                            .multilineTextAlignment(.center)
                        Text(purchases.isUnlocked
                             ? "Thank you! Add as many habits as you like."
                             : "Free Blobby has \(Purchases.freeHabitLimit) buddy spots. Unlock unlimited buddies with one payment.")
                            .font(.cartoon(16, .semibold))
                            .foregroundStyle(Ink.text.opacity(0.65))
                            .multilineTextAlignment(.center)
                    }

                    VStack(alignment: .leading, spacing: 12) {
                        perk("infinity", "Unlimited habits and buddies")
                        perk("checkmark.seal", "Pay once, yours forever. No subscription")
                        perk("person.2", "Shared with your family through Family Sharing")
                        perk("lock", "Still private: no account, nothing leaves your phone")
                    }
                    .padding(18)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .cartoonCard(radius: 22)

                    if !purchases.isUnlocked {
                        Button {
                            Task { await purchases.buy() }
                        } label: {
                            HStack {
                                if purchases.busy { ProgressView().tint(Ink.color) }
                                Text(purchases.product.map { "Unlock for \($0.displayPrice)" } ?? "Unlock Blobby Unlimited")
                                    .font(.cartoon(19))
                            }
                            .foregroundStyle(Ink.color)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 16)
                        }
                        .cartoonCard(radius: 20, fill: HabitColor.sunny.main)
                        .buttonStyle(BouncyButtonStyle())
                        .disabled(purchases.busy)

                        Text("One-time purchase")
                            .font(.cartoon(12, .bold))
                            .foregroundStyle(Ink.text.opacity(0.5))

                        Button("Restore purchase") { Task { await purchases.restore() } }
                            .font(.cartoon(15, .bold))
                            .foregroundStyle(Ink.text.opacity(0.7))
                            .disabled(purchases.busy)
                    }

                    if let message = purchases.message {
                        Text(message)
                            .font(.cartoon(13, .semibold))
                            .foregroundStyle(Ink.text.opacity(0.7))
                            .multilineTextAlignment(.center)
                            .transition(.opacity)
                    }

                    HStack(spacing: 16) {
                        Link("Privacy", destination: URL(string: "https://futureautomate.github.io/ios-blobby/privacy.html")!)
                        Link("Terms", destination: URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!)
                    }
                    .font(.cartoon(12, .bold))
                    .foregroundStyle(Ink.text.opacity(0.5))
                    .padding(.top, 4)
                }
                .padding(20)
            }
        }
        .appAppearance()
        .task { await purchases.load(force: true) }
        .onChange(of: purchases.isUnlocked) { _, unlocked in
            if unlocked {
                SoundFX.shared.play(.fanfare)
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { dismiss() }
            }
        }
        .onDisappear { purchases.message = nil }
    }

    private func perk(_ icon: String, _ text: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 17, weight: .bold))
                .foregroundStyle(HabitColor.grape.tone)
                .frame(width: 26)
            Text(text)
                .font(.cartoon(15, .semibold))
                .foregroundStyle(Ink.text)
        }
    }
}
