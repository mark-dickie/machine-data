import Foundation

/// What has been chosen to show in the menu bar.
public struct ReadoutChoice: Sendable, Equatable {
    private static let standardParts: [Part] = [.processor, .memory]
    public static let standard = ReadoutChoice(parts: standardParts, showsNumbers: true)

    /// Always in the panel's order and never empty, so there is always something in the menu bar to click.
    public private(set) var parts: [Part]
    /// Whether each part's number sits under its name. On unless it has been switched off.
    public var showsNumbers: Bool

    public init(parts: [Part], showsNumbers: Bool) {
        let chosen = Part.allCases.filter(parts.contains)
        self.parts = chosen.isEmpty ? Self.standardParts : chosen
        self.showsNumbers = showsNumbers
    }

    /// Reads back what was saved. Names it does not know are ignored, and numbers show when nothing was saved about them.
    public init(storedNames: [String]?, showsNumbers: Bool?) {
        self.init(parts: (storedNames ?? []).compactMap(Part.init(rawValue:)), showsNumbers: showsNumbers ?? true)
    }

    public var storedNames: [String] { parts.map(\.rawValue) }

    public func shows(_ part: Part) -> Bool { parts.contains(part) }

    /// The last part left cannot be taken away.
    public func canHide(_ part: Part) -> Bool { parts != [part] }

    public mutating func set(_ part: Part, shown: Bool) {
        if shown {
            self = ReadoutChoice(parts: parts + [part], showsNumbers: showsNumbers)
        } else if canHide(part) {
            parts.removeAll { $0 == part }
        }
    }
}

/// One way of drawing the readout: which parts, and whether each carries its number.
public struct ReadoutForm: Sendable, Equatable {
    public let parts: [Part]
    public let showsNumbers: Bool

    public init(parts: [Part], showsNumbers: Bool) {
        self.parts = parts
        self.showsNumbers = showsNumbers
    }
}

public enum ReadoutFit {
    /// Every way of drawing a choice, fullest first: as chosen, then with one part fewer each time.
    /// The last part in the list is the first to go. A part is never shown without its name.
    public static func forms(for choice: ReadoutChoice) -> [ReadoutForm] {
        stride(from: choice.parts.count, through: 1, by: -1).map { count in
            ReadoutForm(parts: Array(choice.parts.prefix(count)), showsNumbers: choice.showsNumbers)
        }
    }

    /// The fullest form no wider than the room. With no limit it is the fullest; when nothing fits it is the barest.
    public static func form(for choice: ReadoutChoice, room: Double?, width: (ReadoutForm) -> Double) -> ReadoutForm {
        let forms = forms(for: choice)
        let barest = ReadoutForm(parts: Array(choice.parts.prefix(1)), showsNumbers: choice.showsNumbers)
        guard let room else { return forms.first ?? barest }
        return forms.first { width($0) <= room } ?? barest
    }

    /// Says what has been left out for want of room, or nothing when the whole choice is showing.
    public static func note(for choice: ReadoutChoice, showing form: ReadoutForm) -> String? {
        guard form.parts.count < choice.parts.count else { return nil }
        return form.parts.count == 1
            ? "Only the first fits in the menu bar right now."
            : "Only the first \(form.parts.count) fit in the menu bar right now."
    }
}

/// One part as the menu bar draws it: a bar, the part's name beside it, and its number under the name.
public struct ReadoutItem: Sendable, Equatable {
    public let part: Part
    /// What the bar is for, in a word: "Processor".
    public let name: String
    /// How full to draw the bar.
    public let level: Double
    /// How much, exactly: "23%". Missing only when numbers have been switched off.
    public let number: String?
    public let strain: StrainLevel

    public init(part: Part, name: String, level: Double, number: String?, strain: StrainLevel) {
        self.part = part
        self.name = name
        self.level = level
        self.number = number
        self.strain = strain
    }
}

public enum ReadoutContent {
    public static func items(for form: ReadoutForm, rows: [PartRow]) -> [ReadoutItem] {
        form.parts.map { part in
            let row = rows.first { $0.part == part }
            return ReadoutItem(
                part: part,
                name: part.name,
                level: row?.level ?? 0,
                number: form.showsNumbers ? row?.brief ?? PanelContent.noReading : nil,
                strain: row?.strain ?? .calm
            )
        }
    }

    /// The worst strain among the parts that are not drawn. It shows as a dot, so strain is never out of sight.
    public static func strainElsewhere(than form: ReadoutForm, rows: [PartRow]) -> StrainLevel {
        rows.filter { !form.parts.contains($0.part) }.map(\.strain).max() ?? .calm
    }

    /// Every chosen reading in words, for the pointer resting on the readout and for VoiceOver:
    /// "Processor 23%, memory 61%". It covers the whole choice, including anything left out for want of room.
    public static func words(for choice: ReadoutChoice, rows: [PartRow]) -> String {
        let readings = choice.parts.compactMap { part in
            rows.first { $0.part == part }.map { "\(part.name.lowercased()) \($0.brief)" }
        }
        let sentence = readings.joined(separator: ", ")
        return sentence.prefix(1).uppercased() + sentence.dropFirst()
    }
}

/// Works out how wide the readout may be so that it never slides behind the camera cut-out in the screen.
///
/// Menu bar items are packed from the right. When one is too wide to clear the cut-out, macOS hides it whole,
/// so the readout keeps itself narrow enough to stay in view.
public struct ReadoutRoom: Sendable {
    /// Where macOS has put the readout, in points across the screen.
    public struct Position: Sendable, Equatable {
        public let leftEdge: Double
        public let rightEdge: Double
        /// The space macOS adds around the picture.
        public let padding: Double
        /// How wide the picture now showing is.
        public let widthShowing: Double

        public init(leftEdge: Double, rightEdge: Double, padding: Double, widthShowing: Double) {
            self.leftEdge = leftEdge
            self.rightEdge = rightEdge
            self.padding = padding
            self.widthShowing = widthShowing
        }
    }

    /// Clear space kept between the readout and the cut-out.
    public static let margin = 6.0

    private var rightEdge: Double?
    private var foundTooWide: Double?

    public init() {}

    /// The widest the readout's picture may be, or nil when there is no limit.
    /// - Parameters:
    ///   - position: nil until macOS has placed the readout.
    ///   - cutOutEnd: where the screen is clear again to the right of the camera cut-out; nil on a screen without one.
    public mutating func width(for position: Position?, cutOutEnd: Double?) -> Double? {
        guard let cutOutEnd else {
            rightEdge = nil
            foundTooWide = nil
            return nil
        }
        guard let position else { return 0 }
        if position.leftEdge < cutOutEnd {
            foundTooWide = min(foundTooWide ?? .infinity, position.widthShowing)
        } else {
            rightEdge = position.rightEdge
        }
        guard let rightEdge else { return 0 }
        let clear = rightEdge - cutOutEnd - position.padding - Self.margin
        let limit = foundTooWide.map { $0 - 1 } ?? .infinity
        return max(0, min(clear, limit))
    }

    /// A width found too wide stays ruled out until something around the readout changes:
    /// another app comes to the front, the screens change, or the choice changes.
    public mutating func surroundingsChanged() {
        foundTooWide = nil
    }
}
