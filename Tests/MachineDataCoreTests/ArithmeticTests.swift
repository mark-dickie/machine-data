import Testing
@testable import MachineDataCore

@Suite("given two readings of each core's running totals")
struct GivenCoreTotals {
    @Suite("when the busy share is worked out")
    struct WhenBusyShareIsWorkedOut {
        @Test("then each core's share is its busy time over all its time")
        func share() {
            let earlier = [CoreTicks(busy: 100, idle: 900), CoreTicks(busy: 50, idle: 50)]
            let later = [CoreTicks(busy: 175, idle: 925), CoreTicks(busy: 50, idle: 150)]
            #expect(ProcessorArithmetic.busyShare(from: earlier, to: later) == [0.75, 0])
        }

        @Test("then a total that rolled over past its largest value still gives the right share")
        func rollover() {
            let earlier = [CoreTicks(busy: UInt32.max - 9, idle: UInt32.max - 29)]
            let later = [CoreTicks(busy: 10, idle: 50)]
            #expect(ProcessorArithmetic.busyShare(from: earlier, to: later) == [0.2])
        }

        @Test("then a core with no time passed reads as idle")
        func noTimePassed() {
            let same = [CoreTicks(busy: 7, idle: 7)]
            #expect(ProcessorArithmetic.busyShare(from: same, to: same) == [0])
        }
    }

    @Suite("when there is no earlier reading to compare with")
    struct WhenThereIsNoEarlierReading {
        @Test("then every core reads as idle")
        func firstReading() {
            let later = [CoreTicks(busy: 10, idle: 10), CoreTicks(busy: 5, idle: 5)]
            #expect(ProcessorArithmetic.busyShare(from: [], to: later) == [0, 0])
        }
    }
}

@Suite("given a running total of bytes")
struct GivenARunningTotal {
    @Suite("when it is read for the first time")
    struct WhenReadForTheFirstTime {
        @Test("then the speed is zero")
        func first() {
            var tracker = RateTracker()
            #expect(tracker.perSecond(total: 5_000, at: 10) == 0)
        }
    }

    @Suite("when it is read again two seconds later")
    struct WhenReadAgain {
        @Test("then the speed is the growth divided by the time")
        func growth() {
            var tracker = RateTracker()
            _ = tracker.perSecond(total: 5_000, at: 10)
            #expect(tracker.perSecond(total: 9_000, at: 12) == 2_000)
        }

        @Test("then a total that went backwards gives zero, and the next reading starts from it")
        func wentBackwards() {
            var tracker = RateTracker()
            _ = tracker.perSecond(total: 5_000, at: 10)
            #expect(tracker.perSecond(total: 100, at: 12) == 0)
            #expect(tracker.perSecond(total: 700, at: 14) == 300)
        }
    }
}

@Suite("given a history that keeps three readings")
struct GivenAHistory {
    @Suite("when five readings are added")
    struct WhenFiveReadingsAreAdded {
        let history: History = {
            var history = History(capacity: 3)
            [1, 2, 3, 4, 5].forEach { history.add($0) }
            return history
        }()

        @Test("then only the newest three are kept, oldest first")
        func keepsNewest() {
            #expect(history.values == [3, 4, 5])
        }

        @Test("then the average of the last two is the mean of the newest two")
        func average() {
            #expect(history.average(ofLast: 2) == 4.5)
        }

        @Test("then the highest is reported")
        func highest() {
            #expect(history.highest == 5)
        }
    }

    @Suite("when nothing has been added")
    struct WhenEmpty {
        @Test("then the average and the highest are zero")
        func empty() {
            let history = History(capacity: 3)
            #expect(history.average(ofLast: 5) == 0)
            #expect(history.highest == 0)
        }
    }
}

@Suite("given the Mac's temperature sensors")
struct GivenTemperatureSensors {
    @Suite("when they are summed up")
    struct WhenSummedUp {
        let heat = HeatArithmetic.summary(
            of: [
                ("PMU tdie1", 60), ("PMU tdie2", 80), ("PMU tdev3", -9202.9), ("PMU tcal", 51.8),
                ("gas gauge battery", 33), ("gas gauge battery", 35), ("NAND CH0 temp", 37), ("als-temp", 0),
            ],
            fans: [FanReading(rpm: 3200)]
        )

        @Test("then the chip reads as its hottest sensor and the average of them all")
        func chip() {
            #expect(heat.chipHottest == 80)
            #expect(heat.chipAverage == 70)
        }

        @Test("then the battery is the average of its sensors and the drive is its own sensor")
        func batteryAndDrive() {
            #expect(heat.battery == 34)
            #expect(heat.drive == 37)
        }

        @Test("then the fans are passed through")
        func fans() {
            #expect(heat.fans == [FanReading(rpm: 3200)])
        }
    }

    @Suite("when a sensor reports a temperature no Mac could have")
    struct WhenASensorIsUnbelievable {
        @Test("then it is left out")
        func leftOut() {
            let heat = HeatArithmetic.summary(of: [("PMU tdie1", 0), ("PMU tdie2", 400), ("PMU tdie3", 55)], fans: [])
            #expect(heat.chipHottest == 55)
            #expect(heat.chipAverage == 55)
        }
    }

    @Suite("when there are no sensors")
    struct WhenThereAreNone {
        @Test("then every temperature is missing")
        func missing() {
            let heat = HeatArithmetic.summary(of: [], fans: [])
            #expect(heat.chipHottest == nil)
            #expect(heat.chipAverage == nil)
            #expect(heat.battery == nil)
            #expect(heat.drive == nil)
        }
    }
}

@Suite("given a memory reading and a storage reading")
struct GivenMemoryAndStorage {
    @Suite("when the share in use is asked for")
    struct WhenShareIsAskedFor {
        @Test("then memory reports used over total")
        func memory() {
            let memory = MemoryReading(totalBytes: 64, appBytes: 16, systemBytes: 0, compressedBytes: 0, spilledToDriveBytes: 0, pressure: .normal)
            #expect(memory.usedFraction == 0.25)
        }

        @Test("then storage reports what is not free over total")
        func storage() {
            let storage = StorageReading(totalBytes: 1000, freeBytes: 250, readBytesPerSecond: 0, writtenBytesPerSecond: 0)
            #expect(storage.usedFraction == 0.75)
            #expect(storage.freeFraction == 0.25)
            #expect(storage.usedBytes == 750)
        }

        @Test("then a drive reporting more free than it holds counts nothing as used")
        func moreFreeThanTotal() {
            let odd = StorageReading(totalBytes: 1000, freeBytes: 1200, readBytesPerSecond: 0, writtenBytesPerSecond: 0)
            #expect(odd.usedBytes == 0)
            #expect(odd.usedFraction == 0)
        }

        @Test("then a reading with no total reports nothing in use")
        func noTotal() {
            let memory = MemoryReading(totalBytes: 0, appBytes: 0, systemBytes: 0, compressedBytes: 0, spilledToDriveBytes: 0, pressure: .normal)
            #expect(memory.usedFraction == 0)
        }
    }
}

@Suite("given what this Mac calls itself")
struct GivenMachineNames {
    let identity = MachineIdentity(
        model: "MacBook Pro (14-inch PROLED XDR Display)",
        chip: "Apple M5 Pro",
        memoryBytes: 64 * 1_073_741_824,
        systemVersion: "macOS 27.2.1",
        startedAt: .distantPast,
        coreGroups: [CoreGroup(name: "Performance", cores: 0..<12), CoreGroup(name: "Super", cores: 12..<18)]
    )

    @Suite("when its short name and core count are asked for")
    struct WhenShortNameIsAskedFor {
        @Test("then the model drops its bracketed detail")
        func shortModel() {
            #expect(GivenMachineNames().identity.shortModel == "MacBook Pro")
        }

        @Test("then the cores of every group are counted together")
        func coreCount() {
            #expect(GivenMachineNames().identity.coreCount == 18)
        }
    }
}
