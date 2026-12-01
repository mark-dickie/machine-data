import Foundation
import Testing
@testable import MachineDataCore

@Suite("given a figure to show")
struct GivenAFigure {
    @Suite("when it is a share")
    struct WhenAShare {
        @Test("then it reads as a whole percentage, never below 0 or above 100", arguments: [
            (0.874, "87%"), (0.005, "1%"), (1.4, "100%"), (-0.2, "0%"),
        ])
        func percent(share: Double, words: String) {
            #expect(Format.percent(share) == words)
        }
    }

    @Suite("when it is an amount of memory")
    struct WhenMemory {
        @Test("then it is counted in steps of 1,024 and drops a pointless .0", arguments: [
            (UInt64(64) * 1_073_741_824, "64 GB"), (UInt64(44_238_476_083), "41.2 GB"),
            (UInt64(723_402_752), "690 MB"), (UInt64(2_048), "2 KB"),
        ])
        func memory(bytes: UInt64, words: String) {
            #expect(Format.memory(bytes) == words)
        }
    }

    @Suite("when it is an amount of storage")
    struct WhenStorage {
        @Test("then it is counted in steps of 1,000", arguments: [
            (UInt64(994_662_584_320), "995 GB"), (UInt64(2_000_000_000_000), "2 TB"),
            (UInt64(1_500_000_000_000), "1.5 TB"), (UInt64(350_000_000), "350 MB"),
        ])
        func storage(bytes: UInt64, words: String) {
            #expect(Format.storage(bytes) == words)
        }
    }

    @Suite("when it is a speed")
    struct WhenASpeed {
        @Test("then small speeds are whole kilobytes and larger ones step up", arguments: [
            (0.0, "0 KB/s"), (310_400.0, "310 KB/s"), (2_440_000.0, "2.4 MB/s"),
            (148_300_000.0, "148 MB/s"), (2_300_000_000.0, "2.3 GB/s"), (-5.0, "0 KB/s"),
        ])
        func speed(bytesPerSecond: Double, words: String) {
            #expect(Format.speed(bytesPerSecond) == words)
        }
    }

    @Suite("when it is a count of cores, a temperature, a fan speed or a power draw")
    struct WhenAMachineFigure {
        @Test("then cores keep one decimal place")
        func cores() {
            #expect(Format.cores(6.13) == "6.1 cores")
            #expect(Format.cores(0) == "0.0 cores")
        }

        @Test("then a temperature is a whole number of degrees")
        func degrees() {
            #expect(Format.degrees(83.6) == "84°")
        }

        @Test("then a fan speed groups its thousands")
        func fanSpeed() {
            #expect(Format.fanSpeed(3200.4) == "3,200 rpm")
            #expect(Format.fanSpeed(0) == "0 rpm")
        }

        @Test("then power under ten watts keeps a decimal place and above it does not")
        func watts() {
            #expect(Format.watts(8.62) == "8.6 W")
            #expect(Format.watts(48.2) == "48 W")
        }
    }

    @Suite("when it is a length of time")
    struct WhenALengthOfTime {
        @Test("then it reads in the two largest units that matter", arguments: [
            (37, "37 min"), (245, "4 h 05 min"), (1440, "1 day 0 h"), (4_440, "3 days 2 h"), (-3, "0 min"),
        ])
        func duration(minutes: Int, words: String) {
            #expect(Format.duration(minutes: minutes) == words)
        }

        @Test("then the time since a moment is counted from that moment to now")
        func since() {
            let start = Date(timeIntervalSince1970: 0)
            #expect(Format.duration(since: start, now: start.addingTimeInterval(245 * 60 + 30)) == "4 h 05 min")
        }
    }
}
