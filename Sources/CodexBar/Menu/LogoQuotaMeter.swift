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
    static func image(for meters: [Self]) -> NSImage {
        let diameter: CGFloat = 18
        let gap: CGFloat = 4
        let width = diameter * CGFloat(meters.count) + gap * CGFloat(max(0, meters.count - 1))
        let image = NSImage(size: NSSize(width: width, height: diameter), flipped: false) { _ in
            guard let context = NSGraphicsContext.current?.cgContext else { return false }
            for (index, meter) in meters.enumerated() {
                context.saveGState()
                context.translateBy(x: CGFloat(index) * (diameter + gap) + diameter / 2, y: diameter / 2)
                Self.drawRing(remaining: meter.remaining, in: context)
                context.setAlpha(meter.remaining == nil ? 0.45 : 1)
                switch meter.provider {
                case .codex: Self.drawTerminalPrompt(in: context)
                case .claude: Self.drawPixelCharacter(in: context)
                default: break
                }
                context.restoreGState()
            }
            return true
        }
        image.isTemplate = true
        return image
    }

    private static func drawRing(remaining: Double?, in context: CGContext) {
        let radius: CGFloat = 8
        let bounds = CGRect(x: -radius, y: -radius, width: radius * 2, height: radius * 2)
        context.setLineWidth(1.5)
        context.setStrokeColor(gray: 0, alpha: 0.3)
        if remaining == nil {
            context.setLineDash(phase: 0, lengths: [2, 2])
        }
        context.strokeEllipse(in: bounds)
        context.setLineDash(phase: 0, lengths: [])
        guard let remaining, remaining > 0 else { return }
        context.setStrokeColor(gray: 0, alpha: 1)
        if remaining >= 100 {
            context.strokeEllipse(in: bounds)
        } else {
            let start = CGFloat.pi / 2
            context.setLineCap(.round)
            context.addArc(
                center: .zero,
                radius: radius,
                startAngle: start,
                endAngle: start - 2 * .pi * CGFloat(remaining / 100),
                clockwise: true)
            context.strokePath()
        }
    }

    private static func drawTerminalPrompt(in context: CGContext) {
        context.setStrokeColor(gray: 0, alpha: 1)
        context.setLineWidth(1.5)
        context.setLineCap(.round)
        context.setLineJoin(.round)
        context.move(to: CGPoint(x: -4, y: 2.5))
        context.addLine(to: CGPoint(x: -1.5, y: 0))
        context.addLine(to: CGPoint(x: -4, y: -2.5))
        context.move(to: CGPoint(x: 0.5, y: -2))
        context.addLine(to: CGPoint(x: 4, y: -2))
        context.strokePath()
    }

    private static func drawPixelCharacter(in context: CGContext) {
        context.setFillColor(gray: 0, alpha: 1)
        context.addRect(CGRect(x: -4, y: -1.5, width: 8, height: 5))
        // Cut out the eyes so they follow the menu bar background in either appearance.
        for x: CGFloat in [-2.5, 1.5] {
            context.addRect(CGRect(x: x, y: 0.5, width: 1, height: 1.5))
        }
        context.fillPath(using: .evenOdd)
        for x: CGFloat in [-5.5, 4] {
            context.fill(CGRect(x: x, y: -0.5, width: 1.5, height: 1.5))
        }
        for x: CGFloat in [-3.5, -2, 1, 2.5] {
            context.fill(CGRect(x: x, y: -3.5, width: 1, height: 2))
        }
    }
}
