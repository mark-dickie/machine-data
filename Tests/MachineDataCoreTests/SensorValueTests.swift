import Foundation
import Testing
@testable import MachineDataCore

@Suite("given a reading from a sensor")
struct GivenASensorReading {
    @Suite("when it is a real number such a sensor could report")
    struct WhenItIsBelievable {
        @Test("then it is kept as it is", arguments: [0.0, 1.0, 2_340.5, 20_000.0])
        func kept(value: Double) {
            #expect(SensorValue.believable(value, in: SensorValue.fanSpeed) == value)
        }
    }

    @Suite("when it is nonsense")
    struct WhenItIsNonsense {
        @Test(
            "then it counts as no reading",
            arguments: [Double.nan, .infinity, -.infinity, -1, 20_001, Double(Float.greatestFiniteMagnitude)]
        )
        func dropped(value: Double) {
            #expect(SensorValue.believable(value, in: SensorValue.fanSpeed) == nil)
        }

        @Test("then a missing reading stays missing")
        func missing() {
            #expect(SensorValue.believable(nil, in: SensorValue.watts) == nil)
        }
    }

    @Suite("when it is turned into a whole number to show")
    struct WhenItIsMadeWhole {
        @Test("then an ordinary reading is rounded to the nearest whole number")
        func rounded() {
            #expect(Format.whole(41.4) == 41)
            #expect(Format.whole(41.5) == 42)
            #expect(Format.whole(-0.4) == 0)
        }

        @Test("then a value that is not a number counts as nothing", arguments: [Double.nan, .infinity, -.infinity])
        func notANumber(value: Double) {
            #expect(Format.whole(value) == 0)
        }

        @Test("then a value beyond counting is held at a figure that can still be shown")
        func beyondCounting() {
            #expect(Format.whole(Double.greatestFiniteMagnitude) == 1_000_000_000_000_000)
            #expect(Format.whole(-Double.greatestFiniteMagnitude) == -1_000_000_000_000_000)
        }

        @Test(
            "then every way of writing a reading copes with nonsense without stopping",
            arguments: [Double.nan, .infinity, -.infinity, Double.greatestFiniteMagnitude]
        )
        func wordsFromNonsense(value: Double) {
            #expect(!Format.percent(value).isEmpty)
            #expect(!Format.speed(value).isEmpty)
            #expect(!Format.degrees(value).isEmpty)
            #expect(!Format.watts(value).isEmpty)
            #expect(!Format.fanSpeed(value).isEmpty)
            #expect(!Format.cores(value).isEmpty)
        }
    }
}

@Suite("given one of macOS's own tools")
struct GivenASystemTool {
    @Suite("when it finishes in time")
    struct WhenItFinishesInTime {
        @Test("then what it printed is handed back")
        func printed() {
            let run = ToolRun.output(of: "/bin/echo", arguments: ["two words"], within: 5)
            #expect(run.output == "two words\n")
            #expect(run.stalled == nil)
        }

        @Test("then a tool that prints more than a pipe holds is still read to its end")
        func longOutput() throws {
            let run = ToolRun.output(of: "/usr/bin/seq", arguments: ["1", "40000"], within: 10)
            let lines = try #require(run.output).split(separator: "\n")
            #expect(lines.count == 40_000)
            #expect(lines.last == "40000")
        }
    }

    @Suite("when it takes longer than it is allowed")
    struct WhenItRunsOutOfTime {
        @Test("then it is stopped, nothing is handed back, and the wait ends at the limit")
        func stopped() async throws {
            let started = Date()
            let run = ToolRun.output(of: "/bin/sleep", arguments: ["30"], within: 0.3)
            let waited = Date().timeIntervalSince(started)
            #expect(run.output == nil)
            #expect(waited < 5)

            let stalled = try #require(run.stalled)
            for _ in 0..<50 where stalled.isRunning {
                try await Task.sleep(for: .milliseconds(100))
            }
            #expect(!stalled.isRunning)
        }
    }

    @Suite("when it cannot be started or it fails")
    struct WhenItFails {
        @Test("then a tool that is not there hands back nothing")
        func notThere() {
            let run = ToolRun.output(of: "/bin/no-such-tool-here", arguments: [], within: 5)
            #expect(run.output == nil)
            #expect(run.stalled == nil)
        }

        @Test("then a tool that reports failure hands back nothing")
        func failure() {
            let run = ToolRun.output(of: "/usr/bin/false", arguments: [], within: 5)
            #expect(run.output == nil)
            #expect(run.stalled == nil)
        }
    }
}
