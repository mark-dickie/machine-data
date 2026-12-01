import Foundation

/// One named reading.
public struct Fact: Sendable, Equatable, Identifiable {
    public let label: String
    public let value: String

    public init(_ label: String, _ value: String) {
        self.label = label
        self.value = value
    }

    public var id: String { label }
}

/// Everything the panel says about one part of the Mac.
public struct PartRow: Sendable, Equatable, Identifiable {
    public let part: Part
    public let strain: StrainLevel
    /// "working hard", "almost full": missing while the part is calm.
    public let strainWords: String?
    /// How far along its scale the part is, from 0 to 1.
    public let level: Double
    /// The part's main reading in words: "23%", "612 GB used of 994 GB".
    public let reading: String
    /// The same reading cut down to one short number for the menu bar: "23%", "62%", "2.4 MB/s", "41 W", "74°".
    public let brief: String
    /// The reading as a tile's heading sets it: the number, set large ("37.5"),
    /// and the few words that complete it, set small ("of 64 GB").
    public let figure: String
    public let figureNote: String
    public let facts: [Fact]

    public var id: Part { part }
}

/// What a full bar means for the two parts that have no natural top.
public struct PanelScales: Sendable, Equatable {
    public let networkBytesPerSecond: Double
    public let powerWatts: Double

    public init(networkBytesPerSecond: Double, powerWatts: Double) {
        self.networkBytesPerSecond = networkBytesPerSecond
        self.powerWatts = powerWatts
    }
}

public enum PanelContent {
    public static let coolestCelsius = 20.0
    public static let hottestCelsius = 110.0
    /// Stands in for a number the Mac does not report.
    public static let noReading = "–"

    public static func rows(for snapshot: Snapshot, evidence: StrainEvidence, scales: PanelScales) -> [PartRow] {
        Part.allCases.compactMap { part -> PartRow? in
            let strain = StrainRules.level(of: part, in: evidence)
            switch part {
            case .processor: return snapshot.processor.cores.isEmpty ? nil : processor(busy: evidence.processorBusy, strain: strain)
            case .graphics: return snapshot.graphics.map { graphics($0, busy: evidence.graphicsBusy ?? $0.busy, strain: strain) }
            case .memory: return snapshot.memory.map { memory($0, strain: strain) }
            case .storage: return snapshot.storage.map { storage($0, strain: strain) }
            case .network: return network(snapshot.network, scale: scales.networkBytesPerSecond, strain: strain)
            case .power: return power(snapshot.power, scale: scales.powerWatts, strain: strain)
            case .heat: return heat(snapshot.heat, strain: strain)
            }
        }
    }

    public static func busiest(_ apps: [AppUsage], count: Int) -> [AppUsage] {
        Array(apps.sorted { ($0.cores, $1.name) > ($1.cores, $0.name) }.prefix(count))
    }

    public static func holdingMostMemory(_ apps: [AppUsage], count: Int) -> [AppUsage] {
        Array(apps.sorted { ($0.memoryBytes, $1.name) > ($1.memoryBytes, $0.name) }.prefix(count))
    }

    /// Where a temperature sits between the coolest and hottest the panel's scale shows.
    public static func heatLevel(_ celsius: Double) -> Double {
        min(1, max(0, (celsius - coolestCelsius) / (hottestCelsius - coolestCelsius)))
    }

    /// The header's line about how long the Mac has been running: "Restarted 18 h 41 min ago".
    public static func sinceRestart(_ start: Date, now: Date) -> String {
        "Restarted \(Format.duration(since: start, now: now)) ago"
    }

    /// "Hot" begins where the chip's first strain mark sits; the heat tile draws a tick there.
    public static var heatMark: (level: Double, label: String) {
        let hot = StrainRules.Mark.chipCelsius.hard
        return (heatLevel(hot), "hot from \(Format.degrees(hot))")
    }

    /// "57 KB/s" becomes the number "57" and the unit "KB/s"; "5%" becomes "5" and "%".
    static func numberAndUnit(_ words: String) -> (number: String, unit: String) {
        if let space = words.lastIndex(of: " ") {
            return (String(words[..<space]), String(words[words.index(after: space)...]))
        }
        if words.hasSuffix("%") {
            return (String(words.dropLast()), "%")
        }
        return (words, "")
    }

    /// "37.5" and "of 64 GB" when both amounts are in the same unit; "900 MB" and "of 64 GB" when they are not.
    static func amountOfTotal(_ amount: String, _ total: String, suffix: String = "") -> (figure: String, note: String) {
        let (number, unit) = numberAndUnit(amount)
        let note = "of \(total)\(suffix)"
        return unit == numberAndUnit(total).unit ? (number, note) : (amount, note)
    }

    private static func row(_ part: Part, _ strain: StrainLevel, level: Double, reading: String, brief: String, figure: (String, String), facts: [Fact]) -> PartRow {
        PartRow(
            part: part,
            strain: strain,
            strainWords: StrainRules.words(for: part, at: strain),
            level: min(1, max(0, level)),
            reading: reading,
            brief: brief,
            figure: figure.0,
            figureNote: figure.1,
            facts: facts
        )
    }

    /// The processor and graphics figures are the same steadied values their strain is judged on,
    /// so the figure and the words beside it can never disagree.
    private static func processor(busy: Double, strain: StrainLevel) -> PartRow {
        row(.processor, strain, level: busy, reading: Format.percent(busy), brief: Format.percent(busy), figure: numberAndUnit(Format.percent(busy)), facts: [])
    }

    private static func graphics(_ reading: GraphicsReading, busy: Double, strain: StrainLevel) -> PartRow {
        row(
            .graphics, strain,
            level: busy,
            reading: Format.percent(busy),
            brief: Format.percent(busy),
            figure: numberAndUnit(Format.percent(busy)),
            facts: [Fact("Memory in use", Format.memory(reading.memoryInUseBytes))]
        )
    }

    private static func memory(_ reading: MemoryReading, strain: StrainLevel) -> PartRow {
        let pressure = switch reading.pressure {
        case .normal: "normal"
        case .high: "high"
        case .critical: "critical"
        }
        return row(
            .memory, strain,
            level: reading.usedFraction,
            reading: "\(Format.memory(reading.usedBytes)) of \(Format.memory(reading.totalBytes))",
            brief: Format.percent(reading.usedFraction),
            figure: amountOfTotal(Format.memory(reading.usedBytes), Format.memory(reading.totalBytes)),
            facts: [
                Fact("Pressure", pressure),
                Fact("Spilled to the drive", reading.spilledToDriveBytes == 0 ? "none" : Format.memory(reading.spilledToDriveBytes)),
            ]
        )
    }

    private static func storage(_ reading: StorageReading, strain: StrainLevel) -> PartRow {
        row(
            .storage, strain,
            level: reading.usedFraction,
            reading: "\(Format.storage(reading.usedBytes)) used of \(Format.storage(reading.totalBytes))",
            brief: Format.percent(reading.usedFraction),
            figure: amountOfTotal(Format.storage(reading.usedBytes), Format.storage(reading.totalBytes), suffix: " used"),
            facts: [
                Fact("Free", Format.storage(reading.freeBytes)),
                Fact("Writing", Format.speed(reading.writtenBytesPerSecond)),
                Fact("Reading", Format.speed(reading.readBytesPerSecond)),
            ]
        )
    }

    private static func network(_ reading: NetworkReading, scale: Double, strain: StrainLevel) -> PartRow {
        guard let connection = reading.connection else {
            return row(.network, strain, level: 0, reading: "Not connected", brief: Format.speed(0), figure: (noReading, "not connected"), facts: [])
        }
        let down = numberAndUnit(Format.speed(reading.downBytesPerSecond))
        let facts = [
            Fact("Up", Format.speed(reading.upBytesPerSecond)),
            Fact(connection, reading.address ?? "no address yet"),
        ]
        return row(
            .network, strain,
            level: scale > 0 ? reading.downBytesPerSecond / scale : 0,
            reading: "\(Format.speed(reading.downBytesPerSecond)) down",
            brief: Format.speed(reading.downBytesPerSecond),
            figure: (down.number, "\(down.unit) down"),
            facts: facts
        )
    }

    private static func power(_ reading: PowerReading, scale: Double, strain: StrainLevel) -> PartRow {
        var facts: [Fact] = []
        if let battery = reading.battery {
            facts.append(Fact("Battery", Format.percent(battery.charge)))
            if battery.onCharger, battery.isCharging, let minutes = battery.minutesUntilFull {
                facts.append(Fact("Full in", Format.duration(minutes: minutes)))
            }
            if !battery.onCharger, let minutes = battery.minutesLeft {
                facts.append(Fact("Time left", "about \(Format.duration(minutes: minutes))"))
            }
        }
        if reading.battery?.onCharger ?? true, let giving = reading.wattsFromCharger, giving >= 0.5 {
            if let rating = reading.chargerRatingWatts, rating > 0 {
                facts.append(Fact("Charger", "\(Format.whole(giving)) of \(Format.watts(Double(rating)))"))
            } else {
                facts.append(Fact("Charger", Format.watts(giving)))
            }
        }
        if let health = reading.battery?.health {
            facts.append(Fact("Battery health", Format.percent(health)))
        }
        if let cycles = reading.battery?.cycles {
            facts.append(Fact("Charge cycles", "\(cycles)"))
        }

        let summary: String
        let brief: String
        let figure: (String, String)
        if let watts = reading.wattsInUse {
            summary = "\(Format.watts(watts)) in use"
            brief = Format.watts(watts)
            figure = (numberAndUnit(brief).number, "W in use")
        } else if let battery = reading.battery {
            summary = "Battery \(Format.percent(battery.charge))"
            brief = Format.percent(battery.charge)
            figure = (brief, "battery")
        } else {
            summary = "No reading"
            brief = noReading
            figure = (noReading, "no reading")
        }
        return row(.power, strain, level: scale > 0 ? (reading.wattsInUse ?? 0) / scale : 0, reading: summary, brief: brief, figure: figure, facts: facts)
    }

    private static func heat(_ reading: HeatReading, strain: StrainLevel) -> PartRow {
        var facts: [Fact] = []
        if let average = reading.chipAverage {
            facts.append(Fact("Chip average", Format.degrees(average)))
        }
        if let battery = reading.battery {
            facts.append(Fact("Battery", Format.degrees(battery)))
        }
        if let drive = reading.drive {
            facts.append(Fact("Storage drive", Format.degrees(drive)))
        }
        for (index, fan) in reading.fans.enumerated() {
            facts.append(Fact("Fan \(index + 1)", fan.rpm >= 1 ? Format.fanSpeed(fan.rpm) : "stopped"))
        }
        return row(
            .heat, strain,
            level: reading.chipHottest.map(heatLevel) ?? 0,
            reading: reading.chipHottest.map { "Chip \(Format.degrees($0))" } ?? "No sensors",
            brief: reading.chipHottest.map(Format.degrees) ?? noReading,
            figure: reading.chipHottest.map { (Format.degrees($0), "chip") } ?? (noReading, "no sensors"),
            facts: facts
        )
    }
}
