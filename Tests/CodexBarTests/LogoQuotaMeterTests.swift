import AppKit
import CodexBarCore
import Testing
@testable import CodexBar

@MainActor
struct LogoQuotaMeterTests {
    private let now = Date(timeIntervalSinceReferenceDate: 100)

    private func window(_ used: Double, resetsAt: Date? = nil, placeholder: Bool = false) -> RateWindow {
        RateWindow(
            usedPercent: used,
            windowMinutes: nil,
            resetsAt: resetsAt,
            resetDescription: nil,
            isSyntheticPlaceholder: placeholder)
    }

    @Test
    func `lowest remaining includes named model quotas and advances at the reset`() {
        let reset = self.now.addingTimeInterval(2)
        let snapshot = UsageSnapshot(
            primary: self.window(40),
            secondary: self.window(80),
            tertiary: self.window(100, placeholder: true),
            extraRateWindows: [
                NamedRateWindow(id: "unknown", title: "Unknown", window: self.window(100), usageKnown: false),
                NamedRateWindow(id: "invalid", title: "Invalid", window: self.window(.nan)),
                NamedRateWindow(id: "scoped", title: "Model quota", window: self.window(95, resetsAt: reset)),
            ],
            updatedAt: self.now)
        let meter = LogoQuotaMeter(provider: .claude, snapshot: snapshot, stale: false, now: self.now)
        #expect(meter.title == "Model quota")
        #expect(meter.remaining == 5)
        #expect(meter.resetsAt == reset)
        #expect(LogoQuotaMeter(provider: .claude, snapshot: snapshot, stale: false, now: reset).remaining == 20)
    }

    @Test
    func `stale and missing data stay distinct from exhausted and fresh quotas`() {
        let snapshot = UsageSnapshot(primary: self.window(110), secondary: nil, updatedAt: self.now)
        #expect(LogoQuotaMeter(provider: .codex, snapshot: snapshot, stale: false, now: self.now).remaining == 0)
        #expect(LogoQuotaMeter(provider: .codex, snapshot: snapshot, stale: true, now: self.now).remaining == nil)
        #expect(LogoQuotaMeter(provider: .codex, snapshot: nil, stale: false, now: self.now).remaining == nil)
    }

    @Test
    func `both logos retain their order and one logo switches on five second boundaries`() {
        let boundary = LogoQuotaMeter.nextRotation(after: self.now)
        #expect(boundary == self.now.addingTimeInterval(5))
        #expect(LogoQuotaMeter.visibleProviders(alternating: false, now: boundary) == [.codex, .claude])
        #expect(LogoQuotaMeter.visibleProviders(alternating: true, now: boundary.addingTimeInterval(-0.01)) == [.codex])
        #expect(LogoQuotaMeter.visibleProviders(alternating: true, now: boundary) == [.claude])
        #expect(LogoQuotaMeter.visibleProviders(alternating: true, now: LogoQuotaMeter.nextRotation(after: boundary)) ==
            [.codex])
    }

    @Test
    func `the template uses equal logo slots in single and paired modes`() {
        let meters = [UsageProvider.codex, .claude].map {
            LogoQuotaMeter(provider: $0, snapshot: nil, stale: false, now: self.now)
        }
        let icon = NSImage(size: NSSize(width: 18, height: 18))
        let single = LogoQuotaMeter.image(for: Array(meters.prefix(1)), icon: { _ in icon })
        let pair = LogoQuotaMeter.image(for: meters, icon: { _ in icon })
        #expect(single.isTemplate && pair.isTemplate)
        #expect(single.size.height == pair.size.height)
        #expect(pair.size.width == 2 * single.size.width + 4)
    }
}
