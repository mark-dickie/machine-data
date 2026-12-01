import AppKit
import MachineDataCore

/// Draws the readings that sit in the menu bar.
///
/// Each part is a small upright bar with the part's name beside it and its number under the name,
/// so the menu bar says what each bar is for and how much it reads. A bar takes the strain colour when its part
/// is straining, and a dot appears when a part that is not shown is straining.
enum MenuBarReadout {
    struct Drawing: Equatable {
        var items: [ReadoutItem]
        var strainElsewhere: StrainLevel
        var onDarkMenuBar: Bool

        var isCalm: Bool {
            strainElsewhere == .calm && items.allSatisfy { $0.strain == .calm }
        }
    }

    private static let height: CGFloat = 22
    private static let barWidth: CGFloat = 5
    private static let barHeight: CGFloat = 18
    private static let gapBesideBar: CGFloat = 4
    private static let gapBetweenParts: CGFloat = 10
    private static let dot: CGFloat = 5
    private static let gapBeforeDot: CGFloat = 4
    /// The two lines sit far enough apart that the tail of a "y" or "g" in a name clears the number beneath it.
    private static let numberBaseline: CGFloat = 2.5
    private static let nameBaseline: CGFloat = 14.5
    /// The name is the quieter of the two lines; the number is the one that changes.
    private static let nameStrength: CGFloat = 0.78
    private static var nameFont: NSFont { NSFont.systemFont(ofSize: 8.5, weight: .medium) }
    private static var numberFont: NSFont { NSFont.monospacedDigitSystemFont(ofSize: 11, weight: .medium) }

    private static let nameWidths: [Part: CGFloat] = Dictionary(uniqueKeysWithValues: Part.allCases.map { part in
        (part, ceil(NSAttributedString(string: part.name, attributes: [.font: nameFont]).size().width))
    })

    /// Each kind of number is given the width of the widest it can be, so the readout holds still as readings change.
    private static let numberWidths: [Part: CGFloat] = {
        let widest: [Part: [String]] = [
            .processor: ["100%"], .graphics: ["100%"], .memory: ["100%"], .storage: ["100%"],
            .network: ["999 KB/s", "99.9 MB/s", "999 MB/s", "9.9 GB/s"],
            .power: ["100 W", "9.9 W"],
            .heat: ["100°"],
        ]
        return widest.mapValues { samples in
            samples.map { ceil(NSAttributedString(string: $0, attributes: [.font: numberFont]).size().width) }.max() ?? 0
        }
    }()

    /// Where each bar and its lettering sit. It is worked out in one place, so the width measured is the width drawn.
    private struct Layout {
        private(set) var bars: [CGFloat] = []
        private(set) var width: CGFloat = 0

        init(parts: [Part], showsNumbers: Bool) {
            for (index, part) in parts.enumerated() {
                if index > 0 {
                    width += gapBetweenParts
                }
                bars.append(width)
                let lettering = max(nameWidths[part] ?? 0, showsNumbers ? numberWidths[part] ?? 0 : 0)
                width += barWidth + gapBesideBar + lettering
            }
        }
    }

    /// How wide a form is drawn, with room kept for the dot so that strain appearing never pushes it behind the cut-out.
    static func width(of form: ReadoutForm) -> CGFloat {
        Layout(parts: form.parts, showsNumbers: form.showsNumbers).width + gapBeforeDot + dot
    }

    /// While everything is calm the picture is a template, so macOS colours it to suit the menu bar.
    static func image(for drawing: Drawing) -> NSImage {
        let showsNumbers = drawing.items.contains { $0.number != nil }
        let layout = Layout(parts: drawing.items.map(\.part), showsNumbers: showsNumbers)
        let hasDot = drawing.strainElsewhere > .calm
        let ink: NSColor = drawing.isCalm || !drawing.onDarkMenuBar ? .black : .white

        let image = NSImage(size: NSSize(width: layout.width + (hasDot ? gapBeforeDot + dot : 0), height: height), flipped: false) { _ in
            for (index, item) in drawing.items.enumerated() {
                let x = layout.bars[index]
                drawBar(level: item.level, at: x, fill: Theme.strain(item.strain) ?? ink, track: ink.withAlphaComponent(0.3))
                let lettering = x + barWidth + gapBesideBar
                if let number = item.number {
                    draw(item.name, font: nameFont, color: ink.withAlphaComponent(nameStrength), at: lettering, baseline: nameBaseline)
                    draw(number, font: numberFont, color: ink, at: lettering, baseline: numberBaseline)
                } else {
                    draw(item.name, font: nameFont, color: ink, at: lettering, baseline: (height - nameFont.capHeight) / 2)
                }
            }
            if hasDot, let tint = Theme.strain(drawing.strainElsewhere) {
                tint.setFill()
                NSBezierPath(ovalIn: NSRect(x: layout.width + gapBeforeDot, y: (height - dot) / 2, width: dot, height: dot)).fill()
            }
            return true
        }
        image.isTemplate = drawing.isCalm
        return image
    }

    private static func draw(_ words: String, font: NSFont, color: NSColor, at x: CGFloat, baseline: CGFloat) {
        NSAttributedString(string: words, attributes: [.font: font, .foregroundColor: color])
            .draw(at: NSPoint(x: x, y: baseline + font.descender))
    }

    private static func drawBar(level: Double, at x: CGFloat, fill: NSColor, track: NSColor) {
        let frame = NSRect(x: x, y: (height - barHeight) / 2, width: barWidth, height: barHeight)
        NSGraphicsContext.saveGraphicsState()
        NSBezierPath(roundedRect: frame, xRadius: 1.5, yRadius: 1.5).addClip()
        track.setFill()
        frame.fill()
        fill.setFill()
        NSRect(x: frame.minX, y: frame.minY, width: frame.width, height: frame.height * CGFloat(min(1, max(0, level)))).fill()
        NSGraphicsContext.restoreGraphicsState()
    }
}
