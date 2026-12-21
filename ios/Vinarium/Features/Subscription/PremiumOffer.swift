import StoreKit

/// One plan as the wall draws it: the App Store's own name and price, never a figure
/// written in the app.
struct PremiumOffer: Identifiable, Equatable {
    let id: String
    let name: String
    let displayPrice: String
    /// The yearly price spread over twelve months, in the storefront's currency.
    var perMonth: String?

    var isYearly: Bool { id == SubscriptionProducts.yearly }
}

extension PremiumOffer {
    init(_ product: Product) {
        self.init(
            id: product.id,
            name: product.displayName,
            displayPrice: product.displayPrice,
            perMonth: product.id == SubscriptionProducts.yearly
                ? (product.price / 12).formatted(product.priceFormatStyle) : nil
        )
    }

    /// The two plans as France sells them, for the previews and the captures.
    static let preview = [
        PremiumOffer(
            id: SubscriptionProducts.yearly, name: "Premium annuel",
            displayPrice: "34,99 €", perMonth: "2,92 €"
        ),
        PremiumOffer(id: SubscriptionProducts.monthly, name: "Premium mensuel", displayPrice: "4,99 €"),
    ]
}

extension SubscriptionStore {
    /// The yearly plan first: it is the one put forward.
    var offers: [PremiumOffer] {
        SubscriptionProducts.all.compactMap { id in
            products.first { $0.id == id }.map(PremiumOffer.init)
        }
    }

    /// What the yearly plan saves against twelve months of the monthly one, computed from the
    /// store's own prices so the label can never contradict them. Nil while either product is
    /// missing, or if the yearly plan does not actually save anything.
    var yearlySavings: Decimal? {
        guard
            let yearly = products.first(where: { $0.id == SubscriptionProducts.yearly }),
            let monthly = products.first(where: { $0.id == SubscriptionProducts.monthly }),
            monthly.price > 0
        else { return nil }
        let twelveMonths = monthly.price * 12
        let savings = (twelveMonths - yearly.price) / twelveMonths
        return savings > 0 ? savings : nil
    }

    /// Whether this Apple ID may still start the yearly plan's free month. An offer of another
    /// length is not announced: the wall says a month.
    func canStartTrial() async -> Bool {
        guard let subscription = products.first(where: { $0.id == SubscriptionProducts.yearly })?.subscription,
            let offer = subscription.introductoryOffer, offer.paymentMode == .freeTrial,
            offer.period.unit == .month, offer.period.value == 1
        else { return false }
        return await subscription.isEligibleForIntroOffer
    }
}
