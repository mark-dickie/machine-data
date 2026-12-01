import Foundation

public struct CoreTicks: Sendable, Equatable {
    public let busy: UInt32
    public let idle: UInt32

    public init(busy: UInt32, idle: UInt32) {
        self.busy = busy
        self.idle = idle
    }
}

public enum ProcessorArithmetic {
    /// How busy each core was between two readings of its running totals, from 0 to 1.
    /// The totals are 32-bit and roll over, so the differences are taken with wrap-around.
    public static func busyShare(from earlier: [CoreTicks], to later: [CoreTicks]) -> [Double] {
        guard earlier.count == later.count else { return later.map { _ in 0 } }
        return zip(earlier, later).map { before, after in
            let busy = Double(after.busy &- before.busy)
            let idle = Double(after.idle &- before.idle)
            let total = busy + idle
            return total > 0 ? busy / total : 0
        }
    }
}

/// Turns a running total (bytes sent, bytes written) into a speed per second.
public struct RateTracker: Sendable {
    private var last: (total: UInt64, time: TimeInterval)?

    public init() {}

    public mutating func perSecond(total: UInt64, at time: TimeInterval) -> Double {
        defer { last = (total, time) }
        guard let last, total >= last.total, time > last.time else { return 0 }
        return Double(total - last.total) / (time - last.time)
    }
}

/// The most recent readings of one value, oldest first.
public struct History: Sendable, Equatable {
    public let capacity: Int
    public private(set) var values: [Double] = []

    public init(capacity: Int) {
        self.capacity = max(1, capacity)
    }

    public mutating func add(_ value: Double) {
        values.append(value)
        if values.count > capacity {
            values.removeFirst(values.count - capacity)
        }
    }

    public var highest: Double { values.max() ?? 0 }

    /// The mean of the newest readings, which steadies a value that jumps about.
    public func average(ofLast count: Int) -> Double {
        let recent = values.suffix(max(1, count))
        return recent.isEmpty ? 0 : recent.reduce(0, +) / Double(recent.count)
    }
}

public enum HeatArithmetic {
    private static let chipSensors = ["PMU tdie", "pACC MTR Temp", "eACC MTR Temp", "GPU MTR Temp", "SOC MTR Temp"]
    private static let batterySensors = ["gas gauge battery"]
    private static let driveSensors = ["NAND"]
    private static let believable = 1.0...130.0

    public static func summary(of temperatures: [(name: String, celsius: Double)], fans: [FanReading]) -> HeatReading {
        func readings(named prefixes: [String]) -> [Double] {
            temperatures
                .filter { reading in prefixes.contains { reading.name.hasPrefix($0) } && believable.contains(reading.celsius) }
                .map(\.celsius)
        }
        func mean(_ values: [Double]) -> Double? {
            values.isEmpty ? nil : values.reduce(0, +) / Double(values.count)
        }
        let chip = readings(named: chipSensors)
        return HeatReading(
            chipHottest: chip.max(),
            chipAverage: mean(chip),
            battery: mean(readings(named: batterySensors)),
            drive: readings(named: driveSensors).max(),
            fans: fans
        )
    }
}

/// A Mac the app has not been tried on can report nonsense from a sensor: a value that is not a number, or one far
/// outside anything such a reading could be. Nonsense counts as no reading, so it can never be shown or stop the app.
public enum SensorValue {
    public static let fanSpeed = 0.0...20_000.0
    public static let fanCount = 0.0...16.0
    public static let watts = 0.0...1_000.0

    public static func believable(_ value: Double?, in range: ClosedRange<Double>) -> Double? {
        guard let value, value.isFinite, range.contains(value) else { return nil }
        return value
    }
}
