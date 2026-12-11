import AppKit
import CodexBarCore

struct LogoQuotaMeter: Hashable {
    let provider: UsageProvider
    let remaining: Double?
    let title: String?
    let resetsAt: Date?

    init(provider: UsageProvider, snapshot: UsageSnapshot?, stale: Bool, now: Date) {
        self.provider = provider
        guard !stale, let snapshot,
              snapshot.identity?.providerID == nil || snapshot.identity?.providerID == provider.instanceID,
              let window = snapshot.measuredRateWindows
                  .filter({ $0.usedPercent.isFinite && ($0.resetsAt.map { $0 > now } ?? true) })
                  .max(by: { $0.usedPercent < $1.usedPercent })
        else {
            self.remaining = nil
            self.title = nil
            self.resetsAt = nil
            return
        }
        self.remaining = min(100, window.remainingPercent)
        self.resetsAt = window.resetsAt
        let metadata = ProviderDescriptorRegistry.descriptor(for: provider).metadata
        if let title = window.title {
            self.title = title
        } else if window == snapshot.primary {
            self.title = metadata.sessionLabel
        } else if window == snapshot.secondary {
            self.title = metadata.weeklyLabel
        } else if window == snapshot.tertiary {
            self.title = metadata.opusLabel
        } else {
            self.title = snapshot.extraRateWindows?.first { $0.usageKnown && $0.window == window }?.title
        }
    }

    private static let interval: TimeInterval = 5

    static func visibleProviders(alternating: Bool, now: Date) -> [UsageProvider] {
        guard alternating else { return [.codex, .claude] }
        let slot = floor(now.timeIntervalSinceReferenceDate / self.interval)
        return slot.truncatingRemainder(dividingBy: 2) == 0 ? [.codex] : [.claude]
    }

    static func nextRotation(after now: Date) -> Date {
        Date(timeIntervalSinceReferenceDate: (floor(now.timeIntervalSinceReferenceDate / self.interval) + 1)
            * self.interval)
    }

    @MainActor
    static func image(for meters: [Self], icon: (UsageProvider) -> NSImage?) -> NSImage {
        let width: CGFloat = 18
        let spacing: CGFloat = 4
        let size = NSSize(width: (width + spacing) * CGFloat(meters.count) - spacing, height: 21)
        let logos = meters.map { icon($0.provider) }
        let image = NSImage(size: size, flipped: false) { _ in
            for (index, meter) in meters.enumerated() {
                let x = CGFloat(index) * (width + spacing)
                logos[index]?.draw(
                    in: NSRect(x: x, y: 3, width: width, height: width),
                    from: .zero,
                    operation: .sourceOver,
                    fraction: meter.remaining == nil ? 0.45 : 1)
                guard let remaining = meter.remaining else { continue }
                var bar = NSRect(x: x + 1, y: 0.5, width: width - 2, height: 2)
                NSColor.black.withAlphaComponent(0.26).setFill()
                NSBezierPath(roundedRect: bar, xRadius: 1, yRadius: 1).fill()
                if remaining > 0 {
                    bar.size.width *= remaining / 100
                    NSColor.black.setFill()
                    NSBezierPath(roundedRect: bar, xRadius: 1, yRadius: 1).fill()
                }
            }
            return true
        }
        image.isTemplate = true
        return image
    }
}
