import CodexBarCore
import Foundation

extension UsageMenuCardView.Model {
    static func subscriptionCreditsSection(
        cost: ProviderCostSnapshot,
        denominatedInCredits: Bool,
        percentStyle: PercentStyle,
        preferredCurrencyCode: String,
        codexCredits: CreditsSnapshot?) -> ProviderCostSection?
    {
        let formatAmount: (Double) -> String = { amount in
            if denominatedInCredits { return UsageFormatter.creditsNumberString(from: amount) }
            return UsageFormatter.convertedCostString(
                amount, preferredCurrency: preferredCurrencyCode, providerCurrency: cost.currencyCode)
        }
        // Codex omits zero from the purchased-credit projection. Restore only an account-paired balance
        // observed with this cost, never the remaining allowance on a personal monthly cap.
        var balance = cost.balance
        if denominatedInCredits, balance == nil, let codexCredits, codexCredits.balanceReadSucceeded,
           codexCredits.updatedAt == cost.balanceUpdatedAt, codexCredits.hasWorkspaceBalance || cost.limit <= 0
        {
            balance = codexCredits.remaining
        }
        let balanceLine = balance.flatMap { amount -> String? in
            guard amount.isFinite else { return nil }
            return denominatedInCredits
                ? L("%@: %@ credits", L("Balance"), formatAmount(amount))
                : "\(L("Balance")): \(formatAmount(amount))"
        }
        if cost.limit > 0, cost.limit.isFinite, cost.used.isFinite {
            let usedPercent = Self.clamped(cost.used / cost.limit * 100)
            let period = cost.period == "Monthly credit limit" ? "Monthly cap" : cost.period
            let label = Self.localizedPeriodLabel(period ?? "This month")
            return ProviderCostSection(
                title: L("Credits"),
                percentUsed: usedPercent,
                spendLine: "\(label): \(formatAmount(cost.used)) / \(formatAmount(cost.limit))",
                percentLine: UsageFormatter.usageLine(
                    remaining: 100 - usedPercent, used: usedPercent, showUsed: percentStyle == .used),
                balanceLine: balanceLine,
                showsInProviderDetails: false,
                percentStyle: percentStyle)
        }
        if let balanceLine {
            return .inlineBalance(title: L("Credits"), value: balanceLine, showsInProviderDetails: false)
        }
        // Claude can report uncapped monthly spend without a prepaid balance.
        guard !denominatedInCredits, cost.limit == 0, cost.period == "This month", cost.used.isFinite, cost.used >= 0
        else { return nil }
        return ProviderCostSection(
            title: L("Extra usage"),
            percentUsed: nil,
            spendLine: "\(L("This month")): \(formatAmount(cost.used))",
            percentLine: nil)
    }
}
