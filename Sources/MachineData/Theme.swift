import AppKit
import MachineDataCore
import SwiftUI

enum Theme {
    static let panelWidth: CGFloat = 380
    static let panelRadius: CGFloat = 20
    static let edge: CGFloat = 12
    static let tileGap: CGFloat = 8
    static let tilePadding: CGFloat = 12
    static let tileRadius: CGFloat = 14
    static var contentWidth: CGFloat { panelWidth - edge * 2 }
    static var tileInnerWidth: CGFloat { contentWidth - tilePadding * 2 }
    static let barHeight: CGFloat = 6
    /// The processor's figure is the panel's one large figure: nearly twice the size of any other tile's.
    static let leadingFigureSize: CGFloat = 36

    /// Cool colours carry readings. Warm colours mean strain and nothing else.
    static let data = adaptive(light: 0x257DE0, dark: 0x338CED)
    static let memorySystem = adaptive(light: 0x00B894, dark: 0x00A888)
    static let memoryCompressed = adaptive(light: 0x6A4CE2, dark: 0x9887EF)
    static let caution = NSColor(rgb: 0xFBB315)
    static let critical = NSColor(rgb: 0xDC3C3D)
    /// A tile is a lighter step of the panel's own material.
    static let tile = adaptive(light: 0xFFFFFF, dark: 0xFFFFFF, lightAlpha: 0.5, darkAlpha: 0.07)
    static let tileEdge = adaptive(light: 0xFFFFFF, dark: 0xFFFFFF, lightAlpha: 0.6, darkAlpha: 0.09)
    /// The ring round a graph's newest point, so it stays clear where it crosses the line.
    static let dotRing = adaptive(light: 0xFFFFFF, dark: 0x2C2C2E)
    /// The unfilled part of every bar. It is neutral so that empty reads as empty, not as more data.
    static let emptyTrack = Color.primary.opacity(0.12)
    static let hairline = Color.primary.opacity(0.1)

    /// A meter is blue while its part is calm and takes the strain colour when it is not.
    static func meterTint(_ level: StrainLevel) -> Color {
        strain(level).map { Color(nsColor: $0) } ?? data
    }

    static func strain(_ level: StrainLevel) -> NSColor? {
        switch level {
        case .calm: nil
        case .workingHard: caution
        case .atLimit: critical
        }
    }

    private static func adaptive(light: UInt32, dark: UInt32, lightAlpha: CGFloat = 1, darkAlpha: CGFloat = 1) -> Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
                ? NSColor(rgb: dark, alpha: darkAlpha)
                : NSColor(rgb: light, alpha: lightAlpha)
        })
    }
}

extension NSColor {
    convenience init(rgb: UInt32, alpha: CGFloat = 1) {
        self.init(
            srgbRed: CGFloat((rgb >> 16) & 0xFF) / 255,
            green: CGFloat((rgb >> 8) & 0xFF) / 255,
            blue: CGFloat(rgb & 0xFF) / 255,
            alpha: alpha
        )
    }
}
