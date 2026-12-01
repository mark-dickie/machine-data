import Foundation
import Testing
@testable import MachineDataCore

private let gigabyte: UInt64 = 1_073_741_824

private func snapshot(
    cores: [Double] = [0.5, 0.7],
    graphics: GraphicsReading? = GraphicsReading(busy: 0.33, memoryInUseBytes: 723_402_752),
    memory: MemoryReading? = MemoryReading(totalBytes: 64 * gigabyte, appBytes: 24 * gigabyte, systemBytes: 6 * gigabyte, compressedBytes: 2 * gigabyte, spilledToDriveBytes: 0, pressure: .normal),
    storage: StorageReading? = StorageReading(totalBytes: 1_000_000_000_000, freeBytes: 382_000_000_000, readBytesPerSecond: 12_000_000, writtenBytesPerSecond: 148_000_000),
    network: NetworkReading = NetworkReading(downBytesPerSecond: 2_400_000, upBytesPerSecond: 310_000, connection: "Wi-Fi", address: "192.168.1.24"),
    power: PowerReading = PowerReading(
        battery: BatteryReading(charge: 1, isCharging: false, onCharger: true, minutesLeft: nil, minutesUntilFull: nil, health: 0.98, cycles: 12),
        wattsInUse: 48, wattsFromCharger: 52, chargerRatingWatts: 96
    ),
    heat: HeatReading = HeatReading(
        chipHottest: 84, chipAverage: 78, battery: 34, drive: 41,
        fans: [FanReading(rpm: 3200), FanReading(rpm: 0)]
    )
) -> Snapshot {
    Snapshot(processor: ProcessorReading(cores: cores), graphics: graphics, memory: memory, storage: storage, network: network, power: power, heat: heat, apps: nil)
}

private func rows(_ snapshot: Snapshot, processorBusy: Double = 0.6, graphicsBusy: Double? = nil) -> [PartRow] {
    let evidence = StrainEvidence(
        processorBusy: processorBusy, graphicsBusy: graphicsBusy ?? snapshot.graphics?.busy, memory: snapshot.memory, storage: snapshot.storage,
        battery: snapshot.power.battery, heat: snapshot.heat, apps: [], coreCount: 18
    )
    return PanelContent.rows(for: snapshot, evidence: evidence, scales: PanelScales(networkBytesPerSecond: 4_800_000, powerWatts: 96))
}

private func row(_ part: Part, in rows: [PartRow]) -> PartRow? {
    rows.first { $0.part == part }
}

@Suite("given a reading of every part of the Mac")
struct GivenAFullReading {
    @Suite("when the panel's rows are written")
    struct WhenRowsAreWritten {
        let written = rows(snapshot())

        @Test("then there is one row per part, in the panel's order")
        func order() {
            #expect(written.map(\.part) == [.processor, .graphics, .memory, .storage, .network, .power, .heat])
        }

        @Test("then the processor row shows the steadied share its strain is judged on, not the latest moment")
        func processor() throws {
            let processor = try #require(row(.processor, in: rows(snapshot(cores: [1, 1]), processorBusy: 0.6)))
            #expect(processor.level == 0.6)
            #expect(processor.reading == "60%")
            #expect(processor.brief == "60%")
            #expect(processor.facts.isEmpty)
        }

        @Test("then the graphics figure follows its steadied share in the same way")
        func steadiedGraphics() throws {
            let graphics = try #require(row(.graphics, in: rows(snapshot(), graphicsBusy: 0.9)))
            #expect(graphics.level == 0.9)
            #expect(graphics.reading == "90%")
            #expect(graphics.strainWords == "working hard")
        }

        @Test("then the graphics row shows how busy it is and the memory it holds")
        func graphics() throws {
            let graphics = try #require(row(.graphics, in: written))
            #expect(graphics.level == 0.33)
            #expect(graphics.reading == "33%")
            #expect(graphics.brief == "33%")
            #expect(graphics.facts == [Fact("Memory in use", "690 MB")])
        }

        @Test("then the memory row adds apps, system and compressed memory into what is in use")
        func memory() throws {
            let memory = try #require(row(.memory, in: written))
            #expect(memory.level == 0.5)
            #expect(memory.reading == "32 GB of 64 GB")
            #expect(memory.brief == "50%")
            #expect(memory.facts == [Fact("Pressure", "normal"), Fact("Spilled to the drive", "none")])
        }

        @Test("then the storage row's figure and level both say how much is used, with the room left and the speeds beneath")
        func storage() throws {
            let storage = try #require(row(.storage, in: written))
            #expect(abs(storage.level - 0.618) < 0.000001)
            #expect(storage.reading == "618 GB used of 1 TB")
            #expect(storage.brief == "62%")
            #expect(storage.facts == [Fact("Free", "382 GB"), Fact("Writing", "148 MB/s"), Fact("Reading", "12.0 MB/s")])
        }

        @Test("then the network row shows the download speed against the recent fastest")
        func network() throws {
            let network = try #require(row(.network, in: written))
            #expect(network.level == 0.5)
            #expect(network.reading == "2.4 MB/s down")
            #expect(network.brief == "2.4 MB/s")
            #expect(network.facts == [Fact("Up", "310 KB/s"), Fact("Wi-Fi", "192.168.1.24")])
        }

        @Test("then the power row shows the watts in use against what the charger can give")
        func power() throws {
            let power = try #require(row(.power, in: written))
            #expect(power.level == 0.5)
            #expect(power.reading == "48 W in use")
            #expect(power.brief == "48 W")
            #expect(power.facts == [
                Fact("Battery", "100%"),
                Fact("Charger", "52 of 96 W"),
                Fact("Battery health", "98%"),
                Fact("Charge cycles", "12"),
            ])
        }

        @Test("then the heat row places the chip between 20° and 110° and lists each temperature and fan")
        func heat() throws {
            let heat = try #require(row(.heat, in: written))
            #expect(heat.level == PanelContent.heatLevel(84))
            #expect(heat.reading == "Chip 84°")
            #expect(heat.brief == "84°")
            #expect(heat.facts == [
                Fact("Chip average", "78°"),
                Fact("Battery", "34°"),
                Fact("Storage drive", "41°"),
                Fact("Fan 1", "3,200 rpm"),
                Fact("Fan 2", "stopped"),
            ])
        }

        @Test("then a Mac that has not yet measured its processor leaves that row out")
        func noProcessorReadingYet() {
            #expect(row(.processor, in: rows(snapshot(cores: []))) == nil)
        }

        @Test("then every row is calm and carries no words of strain")
        func calm() {
            #expect(written.allSatisfy { $0.strain == .calm && $0.strainWords == nil })
        }
    }

    @Suite("when the processor has been busy for a while")
    struct WhenTheProcessorIsStrained {
        @Test("then its row says it is working hard, beside the figure that makes it so, while the others stay calm")
        func strain() {
            let written = rows(snapshot(), processorBusy: 0.9)
            #expect(row(.processor, in: written)?.strain == .workingHard)
            #expect(row(.processor, in: written)?.strainWords == "working hard")
            #expect(row(.processor, in: written)?.reading == "90%")
            #expect(written.filter { $0.strain > .calm }.count == 1)
        }
    }
}

@Suite("given a temperature")
struct GivenATemperature {
    @Suite("when it is placed on the panel's scale")
    struct WhenPlacedOnTheScale {
        @Test("then 20° is the bottom, 110° the top, and anything beyond is held at the ends", arguments: [
            (20.0, 0.0), (65.0, 0.5), (110.0, 1.0), (5.0, 0.0), (140.0, 1.0),
        ])
        func scale(celsius: Double, level: Double) {
            #expect(PanelContent.heatLevel(celsius) == level)
        }
    }
}

@Suite("given readings that are missing or unusual")
struct GivenSparseReadings {
    @Suite("when the Mac reports no graphics, memory or storage reading")
    struct WhenReadingsAreMissing {
        @Test("then those rows are left out")
        func leftOut() {
            let written = rows(snapshot(graphics: nil, memory: nil, storage: nil))
            #expect(written.map(\.part) == [.processor, .network, .power, .heat])
        }
    }

    @Suite("when memory has spilled to the drive under high pressure")
    struct WhenMemoryHasSpilled {
        @Test("then the row says memory is running short and how much has spilled")
        func spilled() throws {
            let tight = MemoryReading(totalBytes: 64 * gigabyte, appBytes: 44 * gigabyte, systemBytes: 8 * gigabyte, compressedBytes: 8 * gigabyte, spilledToDriveBytes: 3 * gigabyte, pressure: .high)
            let memory = try #require(row(.memory, in: rows(snapshot(memory: tight))))
            #expect(memory.strainWords == "running short")
            #expect(memory.reading == "60 GB of 64 GB")
            #expect(memory.facts == [Fact("Pressure", "high"), Fact("Spilled to the drive", "3 GB")])
        }

        @Test("then critical pressure reads as critical")
        func critical() {
            let gone = MemoryReading(totalBytes: 64 * gigabyte, appBytes: 60 * gigabyte, systemBytes: 0, compressedBytes: 0, spilledToDriveBytes: 0, pressure: .critical)
            #expect(row(.memory, in: rows(snapshot(memory: gone)))?.facts.first == Fact("Pressure", "critical"))
        }
    }

    @Suite("when more memory is counted than the Mac has")
    struct WhenMemoryOvercounts {
        @Test("then what is in use is held at the total")
        func heldAtTotal() {
            let over = MemoryReading(totalBytes: 64 * gigabyte, appBytes: 60 * gigabyte, systemBytes: 6 * gigabyte, compressedBytes: 6 * gigabyte, spilledToDriveBytes: 0, pressure: .high)
            #expect(over.usedBytes == 64 * gigabyte)
            #expect(over.usedFraction == 1)
        }
    }

    @Suite("when there is no network connection")
    struct WhenNotConnected {
        @Test("then the network row says so and lists nothing")
        func notConnected() throws {
            let offline = NetworkReading(downBytesPerSecond: 0, upBytesPerSecond: 0, connection: nil, address: nil)
            let network = try #require(row(.network, in: rows(snapshot(network: offline))))
            #expect(network.reading == "Not connected")
            #expect(network.brief == "0 KB/s")
            #expect(network.level == 0)
            #expect(network.facts.isEmpty)
        }
    }

    @Suite("when the connection has no address yet")
    struct WhenThereIsNoAddress {
        @Test("then the connection says it has no address yet")
        func noAddress() {
            let joining = NetworkReading(downBytesPerSecond: 0, upBytesPerSecond: 0, connection: "Wi-Fi", address: nil)
            #expect(row(.network, in: rows(snapshot(network: joining)))?.facts == [Fact("Up", "0 KB/s"), Fact("Wi-Fi", "no address yet")])
        }
    }

    @Suite("when the Mac is running on its battery")
    struct WhenOnBattery {
        @Test("then the power row gives the charge and the time left, and leaves the charger out")
        func onBattery() throws {
            let onBattery = PowerReading(
                battery: BatteryReading(charge: 0.64, isCharging: false, onCharger: false, minutesLeft: 200, minutesUntilFull: nil, health: nil, cycles: nil),
                wattsInUse: 8.62, wattsFromCharger: 0, chargerRatingWatts: nil
            )
            let power = try #require(row(.power, in: rows(snapshot(power: onBattery))))
            #expect(power.reading == "8.6 W in use")
            #expect(power.facts == [Fact("Battery", "64%"), Fact("Time left", "about 3 h 20 min")])
        }
    }

    @Suite("when the battery is charging")
    struct WhenCharging {
        @Test("then the facts say when it will be full")
        func charging() throws {
            let charging = PowerReading(
                battery: BatteryReading(charge: 0.64, isCharging: true, onCharger: true, minutesLeft: nil, minutesUntilFull: 70, health: nil, cycles: nil),
                wattsInUse: 30, wattsFromCharger: 90, chargerRatingWatts: nil
            )
            let power = try #require(row(.power, in: rows(snapshot(power: charging))))
            #expect(power.facts == [Fact("Battery", "64%"), Fact("Full in", "1 h 10 min"), Fact("Charger", "90 W")])
        }
    }

    @Suite("when the Mac reports no power draw")
    struct WhenNoPowerDraw {
        @Test("then the row falls back to the battery's charge")
        func batteryOnly() {
            let batteryOnly = PowerReading(
                battery: BatteryReading(charge: 0.4, isCharging: false, onCharger: false, minutesLeft: nil, minutesUntilFull: nil, health: nil, cycles: nil),
                wattsInUse: nil, wattsFromCharger: nil, chargerRatingWatts: nil
            )
            let power = row(.power, in: rows(snapshot(power: batteryOnly)))
            #expect(power?.reading == "Battery 40%")
            #expect(power?.brief == "40%")
        }

        @Test("then with no battery either it says there is no reading")
        func nothing() throws {
            let none = PowerReading(battery: nil, wattsInUse: nil, wattsFromCharger: nil, chargerRatingWatts: nil)
            let power = try #require(row(.power, in: rows(snapshot(power: none))))
            #expect(power.reading == "No reading")
            #expect(power.brief == "–")
            #expect(power.level == 0)
            #expect(power.facts.isEmpty)
        }
    }

    @Suite("when the Mac has no temperature sensors or fans")
    struct WhenNoSensors {
        @Test("then the heat row says so")
        func noSensors() throws {
            let blank = HeatReading(chipHottest: nil, chipAverage: nil, battery: nil, drive: nil, fans: [])
            let heat = try #require(row(.heat, in: rows(snapshot(heat: blank))))
            #expect(heat.reading == "No sensors")
            #expect(heat.brief == "–")
            #expect(heat.level == 0)
            #expect(heat.facts.isEmpty)
        }
    }
}

@Suite("given the apps that are running")
struct GivenRunningApps {
    static let apps = [
        AppUsage(name: "node", cores: 1.5, memoryBytes: 300),
        AppUsage(name: "Xcode", cores: 6.1, memoryBytes: 900),
        AppUsage(name: "Google Chrome", cores: 0.2, memoryBytes: 2_000),
        AppUsage(name: "Ghostty", cores: 0.4, memoryBytes: 100),
    ]

    @Suite("when the busiest three are asked for")
    struct WhenBusiestAreAskedFor {
        @Test("then they come back by cores in use, most first")
        func busiest() {
            #expect(PanelContent.busiest(GivenRunningApps.apps, count: 3).map(\.name) == ["Xcode", "node", "Ghostty"])
        }
    }

    @Suite("when the three holding the most memory are asked for")
    struct WhenHoldingMostMemoryAreAskedFor {
        @Test("then they come back by memory held, most first")
        func memory() {
            #expect(PanelContent.holdingMostMemory(GivenRunningApps.apps, count: 3).map(\.name) == ["Google Chrome", "Xcode", "node"])
        }
    }
}

@Suite("given a reading of every part, for the tiles")
struct GivenReadingsForTheTiles {
    @Suite("when each tile's heading is written")
    struct WhenHeadingsAreWritten {
        let written = rows(snapshot())

        @Test("then each leads with its number and finishes with the few words that complete it", arguments: [
            (Part.processor, "60", "%"), (.graphics, "33", "%"), (.memory, "32", "of 64 GB"),
            (.network, "2.4", "MB/s down"), (.power, "48", "W in use"), (.heat, "84°", "chip"),
        ])
        func headings(part: Part, figure: String, note: String) {
            let heading = row(part, in: written)
            #expect(heading?.figure == figure)
            #expect(heading?.figureNote == note)
        }

        @Test("then storage says the amount is what is used, dropping the unit when both amounts share it")
        func storage() {
            let sameUnit = StorageReading(totalBytes: 994_000_000_000, freeBytes: 743_000_000_000, readBytesPerSecond: 0, writtenBytesPerSecond: 0)
            let shared = row(.storage, in: rows(snapshot(storage: sameUnit)))
            let mixed = row(.storage, in: written)
            #expect(shared?.figure == "251")
            #expect(shared?.figureNote == "of 994 GB used")
            #expect(mixed?.figure == "618 GB")
            #expect(mixed?.figureNote == "of 1 TB used")
        }
    }

    @Suite("when a reading is missing")
    struct WhenAReadingIsMissing {
        @Test("then the heading shows a dash and says what is missing")
        func missing() {
            let offline = NetworkReading(downBytesPerSecond: 0, upBytesPerSecond: 0, connection: nil, address: nil)
            let noPower = PowerReading(battery: nil, wattsInUse: nil, wattsFromCharger: nil, chargerRatingWatts: nil)
            let noHeat = HeatReading(chipHottest: nil, chipAverage: nil, battery: nil, drive: nil, fans: [])
            let written = rows(snapshot(network: offline, power: noPower, heat: noHeat))
            #expect(row(.network, in: written)?.figure == "–")
            #expect(row(.network, in: written)?.figureNote == "not connected")
            #expect(row(.power, in: written)?.figure == "–")
            #expect(row(.power, in: written)?.figureNote == "no reading")
            #expect(row(.heat, in: written)?.figure == "–")
            #expect(row(.heat, in: written)?.figureNote == "no sensors")
        }

        @Test("then a Mac that reports only its battery leads with the charge")
        func batteryOnly() {
            let batteryOnly = PowerReading(
                battery: BatteryReading(charge: 0.4, isCharging: false, onCharger: false, minutesLeft: nil, minutesUntilFull: nil, health: nil, cycles: nil),
                wattsInUse: nil, wattsFromCharger: nil, chargerRatingWatts: nil
            )
            let power = row(.power, in: rows(snapshot(power: batteryOnly)))
            #expect(power?.figure == "40%")
            #expect(power?.figureNote == "battery")
        }
    }

    @Suite("when the header says how long the Mac has been running")
    struct WhenTheHeaderSaysHowLong {
        @Test("then it is a sentence that starts with a capital")
        func sinceRestart() {
            let start = Date(timeIntervalSince1970: 0)
            #expect(PanelContent.sinceRestart(start, now: start.addingTimeInterval(18 * 3600 + 41 * 60)) == "Restarted 18 h 41 min ago")
        }
    }

    @Suite("when the heat tile asks where hot begins")
    struct WhenHotBegins {
        @Test("then the tick sits at 95° on the scale and says so")
        func mark() {
            #expect(PanelContent.heatMark.level == PanelContent.heatLevel(95))
            #expect(PanelContent.heatMark.label == "hot from 95°")
        }
    }
}
