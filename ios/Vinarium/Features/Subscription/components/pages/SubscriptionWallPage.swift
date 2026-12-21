import SwiftUI

/// What stands in for the app while the account holds no plan. A new account meets it once its
/// cellar is set up, as the free month to start; one whose trial or subscription ended meets it
/// at launch, as the offer to come back, with its cellar still open to look at and to export.
/// Account deletion stays one tap away, as App Review requires.
struct SubscriptionWallPage: View {
    enum Kind {
        /// The Apple ID may still start the free month.
        case trial
        /// The free month was used: the plans as they are.
        case lapsed
    }

    enum Action: Equatable {
        case buy(String)
        case restore, retry, browse, export, account
    }

    /// Nil until the App Store said which offer stands.
    let kind: Kind?
    /// The yearly plan first, then the monthly one. Empty while loading or unreachable.
    let offers: [PremiumOffer]
    var savings: Decimal?
    /// The account filled a cellar under a former plan, which stays open even when the Apple ID
    /// may still start the free month.
    var keepsCellar = false
    var isLoading = false
    var isPurchasing = false
    let onAction: (Action) -> Void

    @State private var chosen = SubscriptionProducts.yearly

    private var yearly: PremiumOffer? { offers.first(where: \.isYearly) }
    private var monthly: PremiumOffer? { offers.first { !$0.isYearly } }

    var body: some View {
        Group {
            if isLoading && offers.isEmpty {
                LoadingStateView()
            } else {
                content(kind ?? .lapsed)
            }
        }
        .background(Color(.systemGroupedBackground))
    }

    private func content(_ kind: Kind) -> some View {
        ScrollView {
            VStack(spacing: 24) {
                header(kind)
                promise
                if offers.isEmpty {
                    unavailable
                } else if kind == .trial, let yearly {
                    trialCard(yearly)
                } else {
                    plans
                }
                if kind == .lapsed || keepsCellar { keptCellar }
                legal
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 24)
        }
        .scrollBounceBehavior(.basedOnSize)
        .safeAreaInset(edge: .bottom) {
            if !offers.isEmpty { purchase(kind) }
        }
    }

    private func header(_ kind: Kind) -> some View {
        VStack(spacing: 12) {
            Image(systemName: "wineglass.fill")
                .font(.system(size: 44))
                .foregroundStyle(.tint)
                .accessibilityHidden(true)
            Text(kind == .trial ? "Un mois offert" : "La cave est toujours là")
                .font(.title.bold())
            Text(
                kind == .trial
                    ? "Vinarium s’utilise avec un abonnement. Le premier mois est offert, et rien n’est prélevé en cas de résiliation avant sa fin."
                    : "Les vins, les emplacements et les notes sont gardés. Un abonnement permet de les compléter à nouveau."
            )
            .font(.subheadline)
            .foregroundStyle(.secondary)
        }
        .multilineTextAlignment(.center)
    }

    private var promise: some View {
        VStack(spacing: 0) {
            promiseRow(
                icon: "camera.viewfinder", title: "Le scan des étiquettes",
                detail: "Une bouteille ou toute une étagère en photo, et chaque fiche se remplit."
            )
            Divider().padding(.leading, 56)
            promiseRow(
                icon: "square.stack.3d.up", title: "Toutes les caves",
                detail: "Une grille par meuble ou par pièce, avec la place de chaque bouteille."
            )
            Divider().padding(.leading, 56)
            promiseRow(
                icon: "calendar.badge.clock", title: "Prix et période de garde",
                detail: "Une estimation du prix et les années où ouvrir la bouteille."
            )
            Divider().padding(.leading, 56)
            promiseRow(
                icon: "person.2", title: "Un abonnement pour le foyer",
                detail: "Les personnes qui partagent la cave en profitent, sans payer en plus."
            )
        }
        .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 16))
    }

    private func promiseRow(
        icon: String, title: LocalizedStringKey, detail: LocalizedStringKey
    ) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon)
                .font(.title3)
                .foregroundStyle(.tint)
                .frame(width: 32)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.subheadline.weight(.semibold))
                Text(detail)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .padding(12)
        .accessibilityElement(children: .combine)
    }

    /// The amount billed once the month is over reads as large as the free month itself:
    /// App Review's rule for a trial.
    private func trialCard(_ yearly: PremiumOffer) -> some View {
        VStack(spacing: 4) {
            Text("1 mois offert, puis \(yearly.displayPrice) par an")
                .font(.headline)
            if let perMonth = yearly.perMonth {
                Text("soit \(perMonth) par mois")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .padding(16)
        .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 16))
    }

    private var plans: some View {
        VStack(spacing: 12) {
            ForEach(offers) { offer in
                planRow(offer)
            }
        }
    }

    private func planRow(_ offer: PremiumOffer) -> some View {
        let isSelected = offer.id == chosen
        return Button {
            chosen = offer.id
        } label: {
            HStack(spacing: 12) {
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(isSelected ? AnyShapeStyle(.tint) : AnyShapeStyle(.tertiary))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(offer.name).font(.headline)
                    HStack(spacing: 8) {
                        if let perMonth = offer.perMonth {
                            Text("soit \(perMonth) par mois")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        if offer.isYearly, let savings {
                            Text("-\(savings.formatted(.percent.precision(.fractionLength(0))))")
                                .font(.caption2.bold())
                                .foregroundStyle(.white)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 3)
                                .background(.tint, in: Capsule())
                        }
                    }
                }
                Spacer(minLength: 8)
                Text(offer.isYearly ? "\(offer.displayPrice) / an" : "\(offer.displayPrice) / mois")
                    .font(.subheadline.weight(.semibold))
            }
            .padding(16)
            .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 16))
            .overlay {
                if isSelected {
                    RoundedRectangle(cornerRadius: 16).strokeBorder(.tint, lineWidth: 2)
                }
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var unavailable: some View {
        VStack(spacing: 12) {
            Text("Les offres ne sont pas disponibles pour le moment.")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            Button("Réessayer") { onAction(.retry) }
                .buttonStyle(.bordered)
        }
        .frame(maxWidth: .infinity)
    }

    /// What an ended subscription leaves open: the cellar to look at, and its export.
    private var keptCellar: some View {
        HStack(spacing: 12) {
            Button { onAction(.browse) } label: {
                Text("Consulter la cave").frame(maxWidth: .infinity)
            }
            .accessibilityIdentifier("wall-browse")
            Button { onAction(.export) } label: {
                Text("Exporter").frame(maxWidth: .infinity)
            }
            .accessibilityIdentifier("wall-export")
        }
        .buttonStyle(.bordered)
        .controlSize(.large)
    }

    private func purchase(_ kind: Kind) -> some View {
        VStack(spacing: 12) {
            Button {
                onAction(.buy(kind == .trial ? SubscriptionProducts.yearly : chosen))
            } label: {
                ZStack {
                    Text(kind == .trial ? "Commencer le mois offert" : "S’abonner")
                        .opacity(isPurchasing ? 0 : 1)
                    if isPurchasing { ProgressView().tint(.white) }
                }
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .accessibilityIdentifier("wall-subscribe")
            if kind == .trial, let monthly {
                Button("Ou \(monthly.displayPrice) par mois, sans essai") {
                    onAction(.buy(monthly.id))
                }
                .font(.subheadline)
                .accessibilityIdentifier("wall-buy-monthly")
            }
        }
        .allowsHitTesting(!isPurchasing)
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
        .background(.bar)
    }

    private var legal: some View {
        VStack(spacing: 12) {
            Text("L’abonnement se renouvelle automatiquement sauf résiliation au moins 24 heures avant la fin de la période en cours. La gestion et la résiliation se font dans les réglages du compte App Store.")
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            HStack(spacing: 16) {
                Link("Conditions d’utilisation", destination: SubscriptionLinks.terms)
                Link("Confidentialité", destination: SubscriptionLinks.privacy)
            }
            HStack(spacing: 16) {
                Button("Restaurer mes achats") { onAction(.restore) }
                    .disabled(isPurchasing)
                Button("Mon compte") { onAction(.account) }
                    .accessibilityIdentifier("wall-account")
            }
        }
        .font(.caption)
        .frame(maxWidth: .infinity)
    }
}

#Preview("Un mois offert") {
    SubscriptionWallPage(kind: .trial, offers: PremiumOffer.preview, savings: 0.42, onAction: { _ in })
}

#Preview("Abonnement terminé") {
    SubscriptionWallPage(kind: .lapsed, offers: PremiumOffer.preview, savings: 0.42, onAction: { _ in })
}

#Preview("Offres indisponibles") {
    SubscriptionWallPage(kind: .lapsed, offers: [], onAction: { _ in })
}

#Preview("Grands caractères") {
    SubscriptionWallPage(kind: .lapsed, offers: PremiumOffer.preview, savings: 0.42, onAction: { _ in })
        .dynamicTypeSize(.accessibility3)
}
