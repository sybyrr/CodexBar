import CodexBarCore
import Foundation
import Testing
@testable import CodexBar

struct SubscriptionCreditsMenuTests {
    @Test(arguments: [ProviderCostMenuCardStyle.claude, .creditsUsage], [false, true])
    func `subscription credit fill and caption use the same direction`(
        style: ProviderCostMenuCardStyle,
        showUsed: Bool) throws
    {
        let monetary = style == .claude
        let section = try #require(UsageMenuCardView.Model.providerCostSection(
            cost: ProviderCostSnapshot(
                used: 25,
                limit: 100,
                currencyCode: monetary ? "USD" : "Credits",
                period: monetary ? "Monthly cap" : "Monthly credit limit",
                balance: 0,
                updatedAt: Date()),
            style: style,
            percentStyle: showUsed ? .used : .left,
            preferredCurrencyCode: "USD"))
        #expect(section.title == "Credits")
        #expect(section.balanceLine == (monetary ? "Balance: $0.00" : "Balance: 0 credits"))
        #expect(section.spendLine == (monetary ? "Monthly cap: $25.00 / $100.00" : "Monthly cap: 25 / 100"))
        #expect(section.displayPercent == (showUsed ? 25 : 75))
        #expect(section.percentLine == (showUsed ? "25% used" : "75% left"))
    }

    @Test(arguments: [ProviderCostMenuCardStyle.claude, .creditsUsage])
    func `a reported zero balance has no bar and a missing balance stays absent`(
        style: ProviderCostMenuCardStyle) throws
    {
        func section(balance: Double?) -> UsageMenuCardView.Model.ProviderCostSection? {
            UsageMenuCardView.Model.providerCostSection(
                cost: ProviderCostSnapshot(
                    used: 0,
                    limit: 0,
                    currencyCode: style == .claude ? "USD" : "Credits",
                    balance: balance,
                    updatedAt: Date()),
                style: style,
                preferredCurrencyCode: "USD")
        }
        let zero = try #require(section(balance: 0))
        #expect(zero.title == "Credits")
        #expect(zero.presentation == .inlineValue)
        #expect(zero.spendLine == (style == .claude ? "Balance: $0.00" : "Balance: 0 credits"))
        #expect(zero.displayPercent == nil)
        #expect(section(balance: nil) == nil)
    }

    @Test
    func `a confirmed Codex zero requires the matching balance observation`() throws {
        let now = Date()
        let zero = CreditsSnapshot(remaining: 0, events: [], updatedAt: now)
        let unread = CreditsSnapshot(remaining: 0, events: [], updatedAt: now, balanceReadSucceeded: false)
        func section(credits: CreditsSnapshot, balanceDate: Date) -> UsageMenuCardView.Model.ProviderCostSection? {
            UsageMenuCardView.Model.providerCostSection(
                cost: ProviderCostSnapshot(
                    used: 0,
                    limit: 0,
                    currencyCode: "Credits",
                    balanceUpdatedAt: balanceDate,
                    updatedAt: now),
                style: .creditsUsage,
                codexCredits: credits)
        }
        let matching = try #require(section(credits: zero, balanceDate: now))
        #expect(matching.spendLine == "Balance: 0 credits")
        #expect(matching.displayPercent == nil)
        #expect(section(credits: zero, balanceDate: now.addingTimeInterval(60)) == nil)
        #expect(section(credits: unread, balanceDate: now) == nil)
    }
}
