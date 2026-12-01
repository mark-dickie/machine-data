import Foundation

public struct CoreGroup: Sendable, Equatable {
    public let name: String
    public let cores: Range<Int>

    public init(name: String, cores: Range<Int>) {
        self.name = name
        self.cores = cores
    }
}

public struct MachineIdentity: Sendable, Equatable {
    public let model: String
    public let chip: String
    public let memoryBytes: UInt64
    public let systemVersion: String
    public let startedAt: Date
    public let coreGroups: [CoreGroup]

    public init(model: String, chip: String, memoryBytes: UInt64, systemVersion: String, startedAt: Date, coreGroups: [CoreGroup]) {
        self.model = model
        self.chip = chip
        self.memoryBytes = memoryBytes
        self.systemVersion = systemVersion
        self.startedAt = startedAt
        self.coreGroups = coreGroups
    }

    public var coreCount: Int { coreGroups.reduce(0) { $0 + $1.cores.count } }

    /// "MacBook Pro (14-inch PROLED XDR Display)" becomes "MacBook Pro".
    public var shortModel: String {
        guard let bracket = model.range(of: " (") else { return model }
        return String(model[..<bracket.lowerBound])
    }
}

public struct ProcessorReading: Sendable, Equatable {
    public let cores: [Double]

    public init(cores: [Double]) {
        self.cores = cores
    }

    public var overall: Double {
        cores.isEmpty ? 0 : cores.reduce(0, +) / Double(cores.count)
    }
}

public struct GraphicsReading: Sendable, Equatable {
    public let busy: Double
    public let memoryInUseBytes: UInt64

    public init(busy: Double, memoryInUseBytes: UInt64) {
        self.busy = busy
        self.memoryInUseBytes = memoryInUseBytes
    }
}

public enum MemoryPressure: Sendable, Equatable {
    case normal, high, critical
}

public struct MemoryReading: Sendable, Equatable {
    public let totalBytes: UInt64
    /// Memory that apps have asked for.
    public let appBytes: UInt64
    /// Memory macOS holds for itself and cannot move.
    public let systemBytes: UInt64
    public let compressedBytes: UInt64
    public let spilledToDriveBytes: UInt64
    public let pressure: MemoryPressure

    public init(totalBytes: UInt64, appBytes: UInt64, systemBytes: UInt64, compressedBytes: UInt64, spilledToDriveBytes: UInt64, pressure: MemoryPressure) {
        self.totalBytes = totalBytes
        self.appBytes = appBytes
        self.systemBytes = systemBytes
        self.compressedBytes = compressedBytes
        self.spilledToDriveBytes = spilledToDriveBytes
        self.pressure = pressure
    }

    public var usedBytes: UInt64 {
        min(totalBytes, appBytes + systemBytes + compressedBytes)
    }

    public var usedFraction: Double {
        totalBytes == 0 ? 0 : min(1, Double(usedBytes) / Double(totalBytes))
    }
}

public struct StorageReading: Sendable, Equatable {
    public let totalBytes: UInt64
    public let freeBytes: UInt64
    public let readBytesPerSecond: Double
    public let writtenBytesPerSecond: Double

    public init(totalBytes: UInt64, freeBytes: UInt64, readBytesPerSecond: Double, writtenBytesPerSecond: Double) {
        self.totalBytes = totalBytes
        self.freeBytes = freeBytes
        self.readBytesPerSecond = readBytesPerSecond
        self.writtenBytesPerSecond = writtenBytesPerSecond
    }

    public var freeFraction: Double {
        totalBytes == 0 ? 1 : min(1, Double(freeBytes) / Double(totalBytes))
    }

    public var usedFraction: Double { 1 - freeFraction }

    public var usedBytes: UInt64 { totalBytes - min(freeBytes, totalBytes) }
}

public struct NetworkReading: Sendable, Equatable {
    public let downBytesPerSecond: Double
    public let upBytesPerSecond: Double
    public let connection: String?
    public let address: String?

    public init(downBytesPerSecond: Double, upBytesPerSecond: Double, connection: String?, address: String?) {
        self.downBytesPerSecond = downBytesPerSecond
        self.upBytesPerSecond = upBytesPerSecond
        self.connection = connection
        self.address = address
    }
}

public struct BatteryReading: Sendable, Equatable {
    public let charge: Double
    public let isCharging: Bool
    public let onCharger: Bool
    public let minutesLeft: Int?
    public let minutesUntilFull: Int?
    public let health: Double?
    public let cycles: Int?

    public init(charge: Double, isCharging: Bool, onCharger: Bool, minutesLeft: Int?, minutesUntilFull: Int?, health: Double?, cycles: Int?) {
        self.charge = charge
        self.isCharging = isCharging
        self.onCharger = onCharger
        self.minutesLeft = minutesLeft
        self.minutesUntilFull = minutesUntilFull
        self.health = health
        self.cycles = cycles
    }
}

public struct PowerReading: Sendable, Equatable {
    public let battery: BatteryReading?
    public let wattsInUse: Double?
    public let wattsFromCharger: Double?
    public let chargerRatingWatts: Int?

    public init(battery: BatteryReading?, wattsInUse: Double?, wattsFromCharger: Double?, chargerRatingWatts: Int?) {
        self.battery = battery
        self.wattsInUse = wattsInUse
        self.wattsFromCharger = wattsFromCharger
        self.chargerRatingWatts = chargerRatingWatts
    }
}

public struct FanReading: Sendable, Equatable {
    public let rpm: Double

    public init(rpm: Double) {
        self.rpm = rpm
    }
}

public struct HeatReading: Sendable, Equatable {
    public let chipHottest: Double?
    public let chipAverage: Double?
    public let battery: Double?
    public let drive: Double?
    public let fans: [FanReading]

    public init(chipHottest: Double?, chipAverage: Double?, battery: Double?, drive: Double?, fans: [FanReading]) {
        self.chipHottest = chipHottest
        self.chipAverage = chipAverage
        self.battery = battery
        self.drive = drive
        self.fans = fans
    }
}

public struct AppUsage: Sendable, Equatable, Identifiable {
    public let name: String
    public let cores: Double
    public let memoryBytes: UInt64

    public init(name: String, cores: Double, memoryBytes: UInt64) {
        self.name = name
        self.cores = cores
        self.memoryBytes = memoryBytes
    }

    public var id: String { name }
}

public struct Snapshot: Sendable, Equatable {
    public let processor: ProcessorReading
    public let graphics: GraphicsReading?
    public let memory: MemoryReading?
    public let storage: StorageReading?
    public let network: NetworkReading
    public let power: PowerReading
    public let heat: HeatReading
    /// Missing on rounds where apps were not measured.
    public let apps: [AppUsage]?

    public init(processor: ProcessorReading, graphics: GraphicsReading?, memory: MemoryReading?, storage: StorageReading?, network: NetworkReading, power: PowerReading, heat: HeatReading, apps: [AppUsage]?) {
        self.processor = processor
        self.graphics = graphics
        self.memory = memory
        self.storage = storage
        self.network = network
        self.power = power
        self.heat = heat
        self.apps = apps
    }
}
