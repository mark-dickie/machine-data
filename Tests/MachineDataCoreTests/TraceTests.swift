import Testing
@testable import MachineDataCore

@Suite("given the last readings of a share, such as how busy the processor is")
struct GivenReadingsOfAShare {
    @Suite("when they are made into a graph")
    struct WhenMadeIntoAGraph {
        @Test("then a calm stretch is drawn against 25%, so its small movements can be seen")
        func calm() {
            let trace = TraceScale.shares([0.05, 0.1, 0.2])
            #expect(trace.topLabel == "25%")
            #expect(trace.values == [0.2, 0.4, 0.8])
        }

        @Test("then the top steps up to 50% and then 100% as the highest reading passes each", arguments: [
            (0.25, "25%"), (0.26, "50%"), (0.5, "50%"), (0.51, "100%"), (1.0, "100%"),
        ])
        func steps(peak: Double, top: String) {
            #expect(TraceScale.shares([0.01, peak]).topLabel == top)
        }

        @Test("then readings outside 0 to 1 are held at the edges of the graph")
        func held() {
            #expect(TraceScale.shares([-0.2, 1.4]).values == [0, 1])
        }

        @Test("then with no readings yet the graph is empty and still says what its top means")
        func empty() {
            #expect(TraceScale.shares([]) == Trace(values: [], topLabel: "25%"))
        }
    }
}

@Suite("given the last readings of a speed, such as download speed")
struct GivenReadingsOfASpeed {
    @Suite("when they are made into a graph")
    struct WhenMadeIntoAGraph {
        @Test("then a trickle is drawn against 100 KB/s")
        func trickle() {
            let trace = TraceScale.speeds([57_000, 20_000])
            #expect(trace.topLabel == "100 KB/s")
            #expect(trace.values == [0.57, 0.2])
        }

        @Test("then the top is the first round figure the fastest reading fits under", arguments: [
            (0.0, "100 KB/s"), (100_000.0, "100 KB/s"), (100_001.0, "250 KB/s"), (300_000.0, "500 KB/s"),
            (900_000.0, "1.0 MB/s"), (2_400_000.0, "2.5 MB/s"), (30_000_000.0, "50.0 MB/s"), (148_000_000.0, "250 MB/s"), (3_000_000_000.0, "5.0 GB/s"),
        ])
        func tops(peak: Double, top: String) {
            #expect(TraceScale.speeds([peak]).topLabel == top)
        }

        @Test("then a speed beyond the last top is held at the top of the graph")
        func beyond() {
            let trace = TraceScale.speeds([40_000_000_000])
            #expect(trace.topLabel == "10.0 GB/s")
            #expect(trace.values == [1])
        }

        @Test("then the top used for the graph is the one the menu bar's network bar is measured against")
        func sharedTop() {
            #expect(TraceScale.speedTop(forPeak: 2_400_000) == 2_500_000)
        }
    }
}
