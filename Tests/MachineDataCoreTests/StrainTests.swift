import Testing
@testable import MachineDataCore

private func evidence(
    processorBusy: Double = 0.2,
    graphicsBusy: Double? = 0.1,
    pressure: MemoryPressure = .normal,
    storageFree: UInt64 = 500,
    battery: BatteryReading? = nil,
    chip: Double? = 50,
    fans: [FanReading] = [],
    apps: [AppUsage] = []
) -> StrainEvidence {
    StrainEvidence(
        processorBusy: processorBusy,
        graphicsBusy: graphicsBusy,
        memory: MemoryReading(totalBytes: 64, appBytes: 32, systemBytes: 0, compressedBytes: 0, spilledToDriveBytes: 0, pressure: pressure),
        storage: StorageReading(totalBytes: 1000, freeBytes: storageFree, readBytesPerSecond: 0, writtenBytesPerSecond: 0),
        battery: battery,
        heat: HeatReading(chipHottest: chip, chipAverage: chip, battery: nil, drive: nil, fans: fans),
        apps: apps,
        coreCount: 18
    )
}

private func battery(charge: Double, onCharger: Bool, minutesLeft: Int? = nil) -> BatteryReading {
    BatteryReading(charge: charge, isCharging: onCharger, onCharger: onCharger, minutesLeft: minutesLeft, minutesUntilFull: nil, health: nil, cycles: nil)
}

@Suite("given a Mac with nothing straining")
struct GivenACalmMac {
    @Suite("when it is judged")
    struct WhenJudged {
        @Test("then no strain is reported")
        func noStrain() {
            #expect(StrainRules.strains(in: evidence()).isEmpty)
        }

        @Test("then every part reads as calm", arguments: Part.allCases)
        func everyPartCalm(part: Part) {
            #expect(StrainRules.level(of: part, in: evidence()) == .calm)
        }
    }
}

@Suite("given a processor that is busy")
struct GivenABusyProcessor {
    @Suite("when its busy share crosses each mark")
    struct WhenItCrossesEachMark {
        @Test("then it is calm below 80%, working hard from 80% and at its limit from 95%", arguments: [
            (0.79, StrainLevel.calm), (0.80, .workingHard), (0.94, .workingHard), (0.95, .atLimit), (1.0, .atLimit),
        ])
        func levels(busy: Double, level: StrainLevel) {
            #expect(StrainRules.level(of: .processor, in: evidence(processorBusy: busy)) == level)
        }
    }

    @Suite("when one app is using most of it")
    struct WhenOneAppIsTheCause {
        let apps = [
            AppUsage(name: "node", cores: 1.5, memoryBytes: 10),
            AppUsage(name: "Xcode", cores: 6.13, memoryBytes: 20),
        ]

        @Test("then the strain names the processor and the app using the most cores")
        func namesTheCause() {
            let strains = StrainRules.strains(in: evidence(processorBusy: 0.87, apps: apps))
            #expect(strains == [
                Strain(part: .processor, level: .workingHard, headline: "Processor working hard", app: "Xcode", cause: "is using 6.1 of 18 cores"),
            ])
        }

        @Test("then at its limit the headline says so")
        func atLimit() {
            let strains = StrainRules.strains(in: evidence(processorBusy: 0.97, apps: apps))
            #expect(strains.first?.headline == "Processor at its limit")
        }
    }

    @Suite("when no app stands out")
    struct WhenNoAppStandsOut {
        @Test("then the strain is reported without a cause")
        func noCause() {
            let quiet = [AppUsage(name: "node", cores: 0.2, memoryBytes: 10)]
            let withQuietApps = StrainRules.strains(in: evidence(processorBusy: 0.87, apps: quiet)).first
            let withNoApps = StrainRules.strains(in: evidence(processorBusy: 0.87)).first
            #expect(withQuietApps?.app == nil)
            #expect(withQuietApps?.cause == nil)
            #expect(withNoApps?.app == nil)
            #expect(withNoApps?.cause == nil)
        }
    }
}

@Suite("given graphics that are busy")
struct GivenBusyGraphics {
    @Suite("when the busy share crosses each mark")
    struct WhenItCrossesEachMark {
        @Test("then it is working hard from 85% and at its limit from 97%", arguments: [
            (0.84, StrainLevel.calm), (0.85, .workingHard), (0.97, .atLimit),
        ])
        func levels(busy: Double, level: StrainLevel) {
            #expect(StrainRules.level(of: .graphics, in: evidence(graphicsBusy: busy)) == level)
        }

        @Test("then the strain has a headline and no cause")
        func headline() {
            let strains = StrainRules.strains(in: evidence(graphicsBusy: 0.9))
            #expect(strains == [Strain(part: .graphics, level: .workingHard, headline: "Graphics working hard", cause: nil)])
        }
    }

    @Suite("when the Mac reports no graphics reading")
    struct WhenThereIsNoReading {
        @Test("then graphics read as calm")
        func calm() {
            #expect(StrainRules.level(of: .graphics, in: evidence(graphicsBusy: nil)) == .calm)
        }
    }
}

@Suite("given memory under pressure")
struct GivenMemoryPressure {
    @Suite("when macOS reports high pressure")
    struct WhenPressureIsHigh {
        @Test("then memory is running short, and the app holding the most is named")
        func runningShort() {
            let apps = [AppUsage(name: "Xcode", cores: 3, memoryBytes: 2 * 1_073_741_824), AppUsage(name: "Google Chrome", cores: 0.1, memoryBytes: 9 * 1_073_741_824)]
            let strains = StrainRules.strains(in: evidence(pressure: .high, apps: apps))
            #expect(strains == [
                Strain(part: .memory, level: .workingHard, headline: "Memory running short", app: "Google Chrome", cause: "is holding 9 GB"),
            ])
        }
    }

    @Suite("when macOS reports critical pressure")
    struct WhenPressureIsCritical {
        @Test("then memory is almost gone")
        func almostGone() {
            let strain = StrainRules.strains(in: evidence(pressure: .critical)).first
            #expect(strain?.level == .atLimit)
            #expect(strain?.headline == "Memory almost gone")
            #expect(strain?.app == nil)
            #expect(strain?.cause == nil)
        }
    }
}

@Suite("given a drive that is filling up")
struct GivenAFillingDrive {
    @Suite("when free space falls past each mark")
    struct WhenFreeSpaceFalls {
        @Test("then it is calm above 10% free, filling up from 10% and almost full from 5%", arguments: [
            (UInt64(101), StrainLevel.calm), (UInt64(100), .workingHard), (UInt64(51), .workingHard), (UInt64(50), .atLimit),
        ])
        func levels(free: UInt64, level: StrainLevel) {
            #expect(StrainRules.level(of: .storage, in: evidence(storageFree: free)) == level)
        }

        @Test("then the strain says how much room is left")
        func cause() {
            let tight = StrainEvidence(
                processorBusy: 0, graphicsBusy: nil, memory: nil,
                storage: StorageReading(totalBytes: 994_000_000_000, freeBytes: 38_000_000_000, readBytesPerSecond: 0, writtenBytesPerSecond: 0),
                battery: nil, heat: HeatReading(chipHottest: nil, chipAverage: nil, battery: nil, drive: nil, fans: []), apps: [], coreCount: 18
            )
            #expect(StrainRules.strains(in: tight) == [
                Strain(part: .storage, level: .atLimit, headline: "Storage almost full", cause: "38 GB free of 994 GB"),
            ])
        }
    }
}

@Suite("given a battery running down")
struct GivenABatteryRunningDown {
    @Suite("when it is not on the charger")
    struct WhenOffTheCharger {
        @Test("then it is low from 20% and almost empty from 10%", arguments: [
            (0.21, StrainLevel.calm), (0.20, .workingHard), (0.10, .atLimit),
        ])
        func levels(charge: Double, level: StrainLevel) {
            #expect(StrainRules.level(of: .power, in: evidence(battery: battery(charge: charge, onCharger: false))) == level)
        }

        @Test("then the strain says how much is left and for how long")
        func cause() {
            let strains = StrainRules.strains(in: evidence(battery: battery(charge: 0.12, onCharger: false, minutesLeft: 35)))
            #expect(strains == [Strain(part: .power, level: .workingHard, headline: "Battery low", cause: "12% left, about 35 min")])
        }

        @Test("then without a time estimate it says only how much is left")
        func causeWithoutTime() {
            let strains = StrainRules.strains(in: evidence(battery: battery(charge: 0.08, onCharger: false)))
            #expect(strains == [Strain(part: .power, level: .atLimit, headline: "Battery almost empty", cause: "8% left")])
        }
    }

    @Suite("when it is on the charger")
    struct WhenOnTheCharger {
        @Test("then a low charge is not a strain")
        func notAStrain() {
            #expect(StrainRules.level(of: .power, in: evidence(battery: battery(charge: 0.05, onCharger: true))) == .calm)
        }
    }

    @Suite("when the Mac has no battery")
    struct WhenThereIsNoBattery {
        @Test("then power reads as calm")
        func calm() {
            #expect(StrainRules.level(of: .power, in: evidence(battery: nil)) == .calm)
        }
    }
}

@Suite("given a chip that is heating up")
struct GivenAHotChip {
    @Suite("when its hottest point crosses each mark")
    struct WhenItCrossesEachMark {
        @Test("then it is running hot from 95° and very hot from 105°", arguments: [
            (94.9, StrainLevel.calm), (95.0, .workingHard), (105.0, .atLimit),
        ])
        func levels(chip: Double, level: StrainLevel) {
            #expect(StrainRules.level(of: .heat, in: evidence(chip: chip)) == level)
        }

        @Test("then the strain gives the temperature and the fastest fan")
        func causeWithFans() {
            let fans = [FanReading(rpm: 5200), FanReading(rpm: 5100)]
            let strains = StrainRules.strains(in: evidence(chip: 97.2, fans: fans))
            #expect(strains == [Strain(part: .heat, level: .workingHard, headline: "Running hot", cause: "Chip at 97°, fans at 5,200 rpm")])
        }

        @Test("then stopped fans are said to be stopped")
        func causeWithStoppedFans() {
            let fans = [FanReading(rpm: 0)]
            #expect(StrainRules.strains(in: evidence(chip: 106, fans: fans)).first?.cause == "Chip at 106°, fans stopped")
        }

        @Test("then a Mac without fans gives only the temperature")
        func causeWithoutFans() {
            #expect(StrainRules.strains(in: evidence(chip: 96)).first?.cause == "Chip at 96°")
        }
    }

    @Suite("when there is no chip temperature")
    struct WhenThereIsNoReading {
        @Test("then heat reads as calm")
        func calm() {
            #expect(StrainRules.level(of: .heat, in: evidence(chip: nil)) == .calm)
        }
    }
}

@Suite("given several parts straining at once")
struct GivenSeveralStrains {
    @Suite("when they are listed")
    struct WhenListed {
        @Test("then the worst comes first, and equal ones keep the order of the panel")
        func worstFirst() {
            let strains = StrainRules.strains(in: evidence(processorBusy: 0.85, graphicsBusy: 0.9, pressure: .critical, chip: 99))
            #expect(strains.map(\.part) == [.memory, .processor, .graphics, .heat])
        }
    }

    @Suite("when the network is as busy as it gets")
    struct WhenTheNetworkIsBusy {
        @Test("then it is never counted as strain")
        func neverStrain() {
            #expect(StrainRules.level(of: .network, in: evidence()) == .calm)
            #expect(StrainRules.headline(for: .network, at: .atLimit) == nil)
        }
    }
}
