import Foundation

public enum Part: String, Sendable, CaseIterable {
    case processor, graphics, memory, storage, network, power, heat

    public var name: String {
        switch self {
        case .processor: "Processor"
        case .graphics: "Graphics"
        case .memory: "Memory"
        case .storage: "Storage"
        case .network: "Network"
        case .power: "Power"
        case .heat: "Heat"
        }
    }
}

public enum StrainLevel: Int, Sendable, Comparable {
    case calm, workingHard, atLimit

    public static func < (left: StrainLevel, right: StrainLevel) -> Bool {
        left.rawValue < right.rawValue
    }
}

/// One part of the Mac that is straining, said in words, with what is causing it when that is known.
public struct Strain: Sendable, Equatable, Identifiable {
    public let part: Part
    public let level: StrainLevel
    public let headline: String
    /// The app behind the strain, kept apart from the sentence so the screen can set its name off:
    /// an app called "yes" or "make" would otherwise read as part of the sentence.
    public let app: String?
    /// What is happening. With an app it follows the app's name: "is using 6.1 of 18 cores".
    public let cause: String?

    public init(part: Part, level: StrainLevel, headline: String, app: String? = nil, cause: String?) {
        self.part = part
        self.level = level
        self.headline = headline
        self.app = app
        self.cause = cause
    }

    public var id: Part { part }
}

/// The steadied readings the strain rules judge.
public struct StrainEvidence: Sendable {
    public var processorBusy: Double
    public var graphicsBusy: Double?
    public var memory: MemoryReading?
    public var storage: StorageReading?
    public var battery: BatteryReading?
    public var heat: HeatReading
    public var apps: [AppUsage]
    public var coreCount: Int

    public init(processorBusy: Double, graphicsBusy: Double?, memory: MemoryReading?, storage: StorageReading?, battery: BatteryReading?, heat: HeatReading, apps: [AppUsage], coreCount: Int) {
        self.processorBusy = processorBusy
        self.graphicsBusy = graphicsBusy
        self.memory = memory
        self.storage = storage
        self.battery = battery
        self.heat = heat
        self.apps = apps
        self.coreCount = coreCount
    }
}

public enum StrainRules {
    /// Where each scale turns from calm to working hard, and from working hard to at its limit.
    public enum Mark {
        public static let processor = (hard: 0.80, limit: 0.95)
        public static let graphics = (hard: 0.85, limit: 0.97)
        public static let storageFree = (hard: 0.10, limit: 0.05)
        public static let batteryCharge = (hard: 0.20, limit: 0.10)
        public static let chipCelsius = (hard: 95.0, limit: 105.0)
    }

    public static func level(of part: Part, in evidence: StrainEvidence) -> StrainLevel {
        switch part {
        case .processor:
            return rising(evidence.processorBusy, Mark.processor)
        case .graphics:
            return evidence.graphicsBusy.map { rising($0, Mark.graphics) } ?? .calm
        case .memory:
            switch evidence.memory?.pressure {
            case .critical: return .atLimit
            case .high: return .workingHard
            case .normal, nil: return .calm
            }
        case .storage:
            return evidence.storage.map { falling($0.freeFraction, Mark.storageFree) } ?? .calm
        case .network:
            return .calm
        case .power:
            guard let battery = evidence.battery, !battery.onCharger else { return .calm }
            return falling(battery.charge, Mark.batteryCharge)
        case .heat:
            return evidence.heat.chipHottest.map { rising($0, Mark.chipCelsius) } ?? .calm
        }
    }

    /// Every part under strain, the worst first.
    public static func strains(in evidence: StrainEvidence) -> [Strain] {
        Part.allCases
            .compactMap { part -> Strain? in
                let level = level(of: part, in: evidence)
                guard let headline = headline(for: part, at: level) else { return nil }
                let culprit = culprit(of: part, in: evidence)
                return Strain(part: part, level: level, headline: headline, app: culprit?.app, cause: culprit?.doing ?? cause(of: part, in: evidence))
            }
            .enumerated()
            .sorted { ($0.element.level, $1.offset) > ($1.element.level, $0.offset) }
            .map(\.element)
    }

    /// The few words that say how a part is straining: "working hard", "almost full".
    public static func words(for part: Part, at level: StrainLevel) -> String? {
        guard level > .calm else { return nil }
        let limit = level == .atLimit
        switch part {
        case .processor, .graphics: return limit ? "at its limit" : "working hard"
        case .memory: return limit ? "almost gone" : "running short"
        case .storage: return limit ? "almost full" : "filling up"
        case .network: return nil
        case .power: return limit ? "battery almost empty" : "battery low"
        case .heat: return limit ? "running very hot" : "running hot"
        }
    }

    /// The same words as a sentence of their own: "Processor working hard", "Battery low".
    static func headline(for part: Part, at level: StrainLevel) -> String? {
        guard let words = words(for: part, at: level) else { return nil }
        switch part {
        case .power, .heat: return words.prefix(1).uppercased() + words.dropFirst()
        case .processor, .graphics, .memory, .storage, .network: return "\(part.name) \(words)"
        }
    }

    /// The app most responsible for a part's strain, and what it is doing.
    static func culprit(of part: Part, in evidence: StrainEvidence) -> (app: String, doing: String)? {
        switch part {
        case .processor:
            guard let app = evidence.apps.max(by: { $0.cores < $1.cores }), app.cores >= 0.5 else { return nil }
            return (app.name, "is using \(Format.oneDecimal(app.cores)) of \(evidence.coreCount) cores")
        case .memory:
            guard let app = evidence.apps.max(by: { $0.memoryBytes < $1.memoryBytes }), app.memoryBytes > 0 else { return nil }
            return (app.name, "is holding \(Format.memory(app.memoryBytes))")
        case .graphics, .storage, .network, .power, .heat:
            return nil
        }
    }

    /// What lies behind a strain that no single app explains.
    static func cause(of part: Part, in evidence: StrainEvidence) -> String? {
        switch part {
        case .storage:
            return evidence.storage.map { "\(Format.storage($0.freeBytes)) free of \(Format.storage($0.totalBytes))" }
        case .power:
            guard let battery = evidence.battery else { return nil }
            let left = "\(Format.percent(battery.charge)) left"
            return battery.minutesLeft.map { "\(left), about \(Format.duration(minutes: $0))" } ?? left
        case .heat:
            guard let chip = evidence.heat.chipHottest else { return nil }
            let fastest = evidence.heat.fans.map(\.rpm).max() ?? 0
            let fans = fastest > 0 ? ", fans at \(Format.fanSpeed(fastest))" : ", fans stopped"
            return "Chip at \(Format.degrees(chip))" + (evidence.heat.fans.isEmpty ? "" : fans)
        case .processor, .graphics, .memory, .network:
            return nil
        }
    }

    private static func rising(_ value: Double, _ mark: (hard: Double, limit: Double)) -> StrainLevel {
        value >= mark.limit ? .atLimit : value >= mark.hard ? .workingHard : .calm
    }

    private static func falling(_ value: Double, _ mark: (hard: Double, limit: Double)) -> StrainLevel {
        value <= mark.limit ? .atLimit : value <= mark.hard ? .workingHard : .calm
    }
}
