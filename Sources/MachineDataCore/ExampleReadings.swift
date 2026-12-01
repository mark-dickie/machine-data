import Foundation

/// Made-up readings of a made-up Mac, used only to draw pictures of the app for its instructions.
/// A picture drawn from these gives nothing away about the Mac it was drawn on, and comes out the same on any Mac.
public enum ExampleReadings {
    public enum Scene: String, Sendable, CaseIterable {
        case calm
        case workingHard = "working-hard"
    }

    private static let gigabyte: UInt64 = 1_073_741_824
    private static let megabyte: UInt64 = 1_048_576
    /// How many readings at the end of a run sit at the scene's full level, so the steadied figures settle there.
    private static let readingsAtFullLevel = 15
    private static let readingsSpentClimbing = 12
    private static let secondsBetweenReadings = 2.0
    /// A fixed run of ups and downs, so every picture comes out the same.
    private static let wave: [Double] = [0, 0.35, 0.7, 0.4, -0.2, -0.65, -0.3, 0.15, 0.55, 0.2, -0.45, -0.1, 0.3, -0.5, 0.6, -0.25, 0.1]

    public static func identity(now: Date = Date()) -> MachineIdentity {
        MachineIdentity(
            model: "MacBook Pro",
            chip: "Apple M5 Pro",
            memoryBytes: 64 * gigabyte,
            systemVersion: "macOS 27.2",
            startedAt: now.addingTimeInterval(-(18 * 3600 + 53 * 60 + 30)),
            coreGroups: [CoreGroup(name: "Performance", cores: 0..<12), CoreGroup(name: "Super", cores: 12..<18)]
        )
    }

    /// A run of readings two seconds apart, the last of them taken at `now`.
    public static func snapshots(_ scene: Scene, count: Int, endingAt now: Date = Date()) -> [Snapshot] {
        let count = max(1, count)
        return (0..<count).map { reading in
            snapshot(
                scene,
                reading: reading,
                share: shareOfFullLevel(reading: reading, of: count),
                secondsSinceStart: Double(reading) * secondsBetweenReadings
            )
        }
    }

    private static func snapshot(_ scene: Scene, reading: Int, share: Double, secondsSinceStart: Double) -> Snapshot {
        let strained = scene == .workingHard ? share : 0
        func between(_ calm: Double, _ hard: Double) -> Double { calm + (hard - calm) * strained }

        let drift = 0.02 * wobble(reading)
        let performance = between(0.05, 0.93)
        let superTier = between(0.09, 0.72)
        let spread = between(0.03, 0.05)
        let cores = (0..<18).map { core -> Double in
            let level = core < 12 ? performance : superTier
            return min(1, max(0.01, level + drift + spread * wobble(reading * 3 + core * 5)))
        }

        let appBytes = bytes(between(21.6, 23.0))
        let systemBytes = bytes(4.8)
        let compressedBytes = bytes(between(3.1, 3.3))
        let batteryCharge = between(1.0, 0.84)
        let onCharger = true
        let charging = scene == .workingHard

        return Snapshot(
            processor: ProcessorReading(cores: cores),
            graphics: GraphicsReading(
                busy: min(1, max(0, between(0.02, 0.12) + 0.01 * abs(wobble(reading * 2 + 1)))),
                memoryInUseBytes: bytes(between(0.7, 2.1))
            ),
            memory: MemoryReading(
                totalBytes: 64 * gigabyte,
                appBytes: appBytes,
                systemBytes: systemBytes,
                compressedBytes: compressedBytes,
                spilledToDriveBytes: 0,
                pressure: .normal
            ),
            storage: StorageReading(
                totalBytes: 994_300_000_000,
                freeBytes: 612_000_000_000,
                readBytesPerSecond: Double(megabyte) * max(0, between(0.4, 38) + between(0.3, 9) * wobble(reading * 4 + 2)),
                writtenBytesPerSecond: Double(megabyte) * max(0, between(1.2, 21) + between(0.8, 6) * wobble(reading * 6 + 5))
            ),
            network: NetworkReading(
                downBytesPerSecond: max(4_000, between(57_000, 177_000) + between(30_000, 42_000) * wobble(reading)),
                upBytesPerSecond: max(500, between(3_000, 9_000) + between(1_500, 3_000) * wobble(reading * 2 + 7)),
                connection: "Wi-Fi",
                address: "192.168.1.20"
            ),
            power: PowerReading(
                battery: BatteryReading(
                    charge: batteryCharge,
                    isCharging: charging,
                    onCharger: onCharger,
                    minutesLeft: nil,
                    minutesUntilFull: charging ? 38 : nil,
                    health: 0.98,
                    cycles: 12
                ),
                wattsInUse: max(1, between(9.8, 71) + between(1.2, 2.5) * wobble(reading * 3 + 4)),
                wattsFromCharger: between(10.2, 78),
                chargerRatingWatts: 94
            ),
            heat: HeatReading(
                chipHottest: between(43, 88) + 1.5 * strained * wobble(reading * 2 + 3),
                chipAverage: between(41, 84) + 1.5 * strained * wobble(reading * 2 + 3),
                battery: between(31, 35),
                drive: between(34, 41),
                fans: [FanReading(rpm: (strained * 3400).rounded()), FanReading(rpm: (strained * 3250).rounded())]
            ),
            apps: apps(scene, reading: reading, strained: strained)
        )
    }

    /// Programs every Mac has, so the pictures name nothing that says whose Mac it is.
    private static func apps(_ scene: Scene, reading: Int, strained: Double) -> [AppUsage] {
        func between(_ calm: Double, _ hard: Double) -> Double { calm + (hard - calm) * strained }
        func jitter(_ seed: Int) -> Double { 0.04 * abs(wobble(reading + seed)) }
        return [
            AppUsage(name: "Xcode", cores: between(0.4, 14.2) + jitter(1), memoryBytes: bytes(between(6.1, 7.4))),
            AppUsage(name: "Simulator", cores: between(0.0, 0.9) + jitter(4), memoryBytes: bytes(between(2.2, 4.9))),
            AppUsage(name: "Safari", cores: between(0.2, 0.3) + jitter(7), memoryBytes: bytes(4.7)),
            AppUsage(name: "Photos", cores: 0.1 + jitter(10), memoryBytes: bytes(3.0)),
            AppUsage(name: "Mail", cores: 0.1 + jitter(13), memoryBytes: bytes(1.1)),
            AppUsage(name: "Music", cores: jitter(16), memoryBytes: bytes(0.6)),
            AppUsage(name: "Finder", cores: jitter(3), memoryBytes: bytes(0.5)),
            AppUsage(name: "Notes", cores: jitter(8), memoryBytes: bytes(0.4)),
            AppUsage(name: "Calendar", cores: jitter(11), memoryBytes: bytes(0.3)),
            AppUsage(name: "Preview", cores: jitter(14), memoryBytes: bytes(0.3)),
            AppUsage(name: "Terminal", cores: jitter(2), memoryBytes: bytes(0.2)),
            AppUsage(name: "Reminders", cores: jitter(5), memoryBytes: bytes(0.2)),
        ]
    }

    /// Calm until near the end, then a climb, then steady at the scene's full level.
    private static func shareOfFullLevel(reading: Int, of count: Int) -> Double {
        let fromEnd = count - 1 - reading
        if fromEnd < readingsAtFullLevel { return 1 }
        let climbStarts = readingsAtFullLevel + readingsSpentClimbing
        return fromEnd < climbStarts ? Double(climbStarts - fromEnd) / Double(readingsSpentClimbing) : 0
    }

    private static func wobble(_ index: Int) -> Double {
        wave[((index % wave.count) + wave.count) % wave.count]
    }

    private static func bytes(_ gigabytes: Double) -> UInt64 {
        UInt64((gigabytes * Double(gigabyte)).rounded())
    }
}
