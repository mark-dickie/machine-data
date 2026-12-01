import CMachineReadings
import Foundation
import IOKit.ps
import SystemConfiguration

/// Takes one reading of every part of the Mac each time it is asked.
/// It works on its own queue so a slow reading never holds up the screen.
public actor MachineSampler {
    private let queue = DispatchSerialQueue(label: "machine-data.sampler", qos: .utility)

    public nonisolated var unownedExecutor: UnownedSerialExecutor {
        queue.asUnownedSerialExecutor()
    }

    private static let spaceCheckInterval: TimeInterval = 30
    /// Listing the running apps takes a fraction of a second. Past this long the listing is stopped and that
    /// reading goes without its apps.
    private static let longestAppListing: TimeInterval = 4
    /// Apps measured over less than this are too coarse to trust, because the system counts processor time in hundredths of a second.
    private static let shortestAppMeasure: TimeInterval = 1

    private let controller = Controller()
    private let thermometers = Thermometers()
    private let networkSettings = SCDynamicStoreCreate(nil, "MachineData" as CFString, nil, nil)

    private var earlierTicks: [CoreTicks] = []
    private var received = RateTracker()
    private var sent = RateTracker()
    private var driveRead = RateTracker()
    private var driveWritten = RateTracker()
    private var space: (total: UInt64, free: UInt64, checkedAt: TimeInterval)?
    private var earlierPrograms: (byID: [Int32: ProgramSample], at: TimeInterval)?
    /// A listing that ran out of time and has not gone yet. No new listing starts while it is still there.
    private var stalledListing: Process?
    private var connectionNames: [String: String] = [:]
    /// How many fans the Mac has. It never changes, so it is read once.
    private var fanCount: Int?

    public init() {}

    /// Apps are measured only when asked, because listing every program costs more than the other readings together.
    public func sample(includingApps: Bool) -> Snapshot {
        let now = ProcessInfo.processInfo.systemUptime
        return Snapshot(
            processor: readProcessor(),
            graphics: readGraphics(),
            memory: readMemory(),
            storage: readStorage(at: now),
            network: readNetwork(at: now),
            power: readPower(),
            heat: readHeat(),
            apps: includingApps ? readApps(at: now) : forgetApps()
        )
    }

    private func readProcessor() -> ProcessorReading {
        var busy = [UInt32](repeating: 0, count: 256)
        var idle = [UInt32](repeating: 0, count: 256)
        let count = Int(MDCoreTicks(&busy, &idle, Int32(busy.count)))
        guard count > 0 else { return ProcessorReading(cores: []) }
        let ticks = (0..<count).map { CoreTicks(busy: busy[$0], idle: idle[$0]) }
        defer { earlierTicks = ticks }
        guard !earlierTicks.isEmpty else { return ProcessorReading(cores: []) }
        return ProcessorReading(cores: ProcessorArithmetic.busyShare(from: earlierTicks, to: ticks))
    }

    private func readGraphics() -> GraphicsReading? {
        var busy: Int32 = 0
        var memory: UInt64 = 0
        guard MDGraphicsRead(&busy, &memory) else { return nil }
        return GraphicsReading(busy: min(1, max(0, Double(busy) / 100)), memoryInUseBytes: memory)
    }

    private func readMemory() -> MemoryReading? {
        var memory = MDMemory()
        guard MDMemoryRead(&memory) else { return nil }
        let pressure: MemoryPressure = memory.pressureLevel >= 4 ? .critical : memory.pressureLevel >= 2 ? .high : .normal
        return MemoryReading(
            totalBytes: memory.totalBytes,
            appBytes: memory.appPages * memory.pageSize,
            systemBytes: memory.wiredPages * memory.pageSize,
            compressedBytes: memory.compressedPages * memory.pageSize,
            spilledToDriveBytes: memory.swapUsedBytes,
            pressure: pressure
        )
    }

    private func readStorage(at now: TimeInterval) -> StorageReading? {
        if space == nil || now - (space?.checkedAt ?? 0) >= Self.spaceCheckInterval {
            let values = try? URL(fileURLWithPath: "/").resourceValues(forKeys: [.volumeTotalCapacityKey, .volumeAvailableCapacityForImportantUsageKey])
            if let total = values?.volumeTotalCapacity, let free = values?.volumeAvailableCapacityForImportantUsage {
                space = (UInt64(max(0, total)), UInt64(max(0, free)), now)
            }
        }
        guard let space else { return nil }

        var read: UInt64 = 0
        var written: UInt64 = 0
        let counted = MDStorageBytes(&read, &written)
        return StorageReading(
            totalBytes: space.total,
            freeBytes: space.free,
            readBytesPerSecond: counted ? driveRead.perSecond(total: read, at: now) : 0,
            writtenBytesPerSecond: counted ? driveWritten.perSecond(total: written, at: now) : 0
        )
    }

    private func readNetwork(at now: TimeInterval) -> NetworkReading {
        var counters = [MDInterfaceCounters](repeating: MDInterfaceCounters(), count: 64)
        let count = Int(MDInterfaceCountersRead(&counters, Int32(counters.count)))
        var down = 0.0
        var up = 0.0
        if count > 0 {
            var totalReceived: UInt64 = 0
            var totalSent: UInt64 = 0
            for counter in counters.prefix(count) where CText.string(inField: counter.name).hasPrefix("en") {
                totalReceived &+= counter.received
                totalSent &+= counter.sent
            }
            down = received.perSecond(total: totalReceived, at: now)
            up = sent.perSecond(total: totalSent, at: now)
        }

        let global = networkSettings.flatMap { SCDynamicStoreCopyValue($0, "State:/Network/Global/IPv4" as CFString) } as? [String: Any]
        guard let interface = global?["PrimaryInterface"] as? String else {
            return NetworkReading(downBytesPerSecond: down, upBytesPerSecond: up, connection: nil, address: nil)
        }
        var address = [CChar](repeating: 0, count: 64)
        let hasAddress = MDInterfaceAddress(interface, &address, Int32(address.count))
        return NetworkReading(
            downBytesPerSecond: down,
            upBytesPerSecond: up,
            connection: connectionName(for: interface),
            address: hasAddress ? CText.string(in: address) : nil
        )
    }

    /// "en0" becomes the name macOS shows for it, such as "Wi-Fi".
    private func connectionName(for interface: String) -> String {
        if let known = connectionNames[interface] { return known }
        for candidate in (SCNetworkInterfaceCopyAll() as? [SCNetworkInterface]) ?? [] {
            guard let identifier = SCNetworkInterfaceGetBSDName(candidate) as String?,
                  let name = SCNetworkInterfaceGetLocalizedDisplayName(candidate) as String?
            else { continue }
            connectionNames[identifier] = name
        }
        return connectionNames[interface] ?? interface
    }

    private func readPower() -> PowerReading {
        let adapter = IOPSCopyExternalPowerAdapterDetails()?.takeRetainedValue() as? [String: Any]
        return PowerReading(
            battery: readBattery(),
            wattsInUse: SensorValue.believable(controller.number("PSTR"), in: SensorValue.watts),
            wattsFromCharger: SensorValue.believable(controller.number("PDTR"), in: SensorValue.watts),
            chargerRatingWatts: adapter?[kIOPSPowerAdapterWattsKey] as? Int
        )
    }

    private func readBattery() -> BatteryReading? {
        guard let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let sources = IOPSCopyPowerSourcesList(info)?.takeRetainedValue() as? [CFTypeRef]
        else { return nil }
        for source in sources {
            guard let details = IOPSGetPowerSourceDescription(info, source)?.takeUnretainedValue() as? [String: Any],
                  details[kIOPSTypeKey] as? String == kIOPSInternalBatteryType,
                  let charge = details[kIOPSCurrentCapacityKey] as? Int,
                  let full = details[kIOPSMaxCapacityKey] as? Int, full > 0
            else { continue }

            var cycles: Int32 = 0
            var present: Int32 = 0
            var original: Int32 = 0
            let worn = MDBatteryWear(&cycles, &present, &original) && original > 0
            func minutes(_ key: String) -> Int? {
                (details[key] as? Int).flatMap { $0 > 0 ? $0 : nil }
            }
            return BatteryReading(
                charge: min(1, Double(charge) / Double(full)),
                isCharging: details[kIOPSIsChargingKey] as? Bool ?? false,
                onCharger: details[kIOPSPowerSourceStateKey] as? String == kIOPSACPowerValue,
                minutesLeft: minutes(kIOPSTimeToEmptyKey),
                minutesUntilFull: minutes(kIOPSTimeToFullChargeKey),
                health: worn ? min(1, Double(present) / Double(original)) : nil,
                cycles: worn ? Int(cycles) : nil
            )
        }
        return nil
    }

    private func readHeat() -> HeatReading {
        let count = fanCount ?? Format.whole(SensorValue.believable(controller.number("FNum"), in: SensorValue.fanCount) ?? 0)
        fanCount = count
        let fans = (0..<count).compactMap { fan in
            SensorValue.believable(controller.number("F\(fan)Ac"), in: SensorValue.fanSpeed).map(FanReading.init(rpm:))
        }
        return HeatArithmetic.summary(of: thermometers.read(), fans: fans)
    }

    /// Lists the running programs now, so the next reading has something to compare with.
    public func startMeasuringApps() {
        _ = readApps(at: ProcessInfo.processInfo.systemUptime)
    }

    private func readApps(at now: TimeInterval) -> [AppUsage]? {
        if let earlierPrograms, now - earlierPrograms.at < Self.shortestAppMeasure { return nil }
        if let stalledListing {
            guard !stalledListing.isRunning else { return nil }
            self.stalledListing = nil
        }
        let run = ToolRun.output(of: "/bin/ps", arguments: ["-A", "-ww", "-o", "pid=,time=,rss=,comm="], within: Self.longestAppListing)
        stalledListing = run.stalled
        guard let listing = run.output else { return nil }
        let programs = AppList.samples(fromProgramList: listing)
        defer { earlierPrograms = (Dictionary(programs.map { ($0.id, $0) }, uniquingKeysWith: { $1 }), now) }
        guard let earlierPrograms else { return nil }
        return AppList.usage(from: earlierPrograms.byID, to: programs, over: now - earlierPrograms.at)
    }

    private func forgetApps() -> [AppUsage]? {
        earlierPrograms = nil
        return nil
    }

}

/// The controller that reports fan speeds and power draw.
private final class Controller {
    private let handle = MDControllerOpen()

    deinit {
        MDControllerClose(handle)
    }

    func number(_ key: String) -> Double? {
        var value = 0.0
        return MDControllerReadNumber(handle, key, &value) ? value : nil
    }
}

private final class Thermometers {
    private let handle = MDThermometersOpen()

    deinit {
        MDThermometersClose(handle)
    }

    func read() -> [(name: String, celsius: Double)] {
        var readings = [MDTemperature](repeating: MDTemperature(), count: 160)
        let count = Int(MDThermometersRead(handle, &readings, Int32(readings.count)))
        return readings.prefix(count).map { (CText.string(inField: $0.name), $0.celsius) }
    }
}
