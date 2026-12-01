import Foundation

/// The recent history of one reading, ready to draw: each value as a share of the graph's top,
/// with what that top means in words, so a graph is never an empty box with no scale.
public struct Trace: Sendable, Equatable {
    public let values: [Double]
    public let topLabel: String

    public init(values: [Double], topLabel: String) {
        self.values = values
        self.topLabel = topLabel
    }
}

public enum TraceScale {
    /// The tops a graph of shares may take. A calm Mac is drawn against 25%, so its small movements can be seen.
    static let shareTops = [0.25, 0.5, 1.0]

    /// The tops a graph of speeds may take, in bytes a second, from 100 KB/s to 10 GB/s.
    static let speedTops: [Double] = [1, 2.5, 5].flatMap { step in
        [100_000.0, 1_000_000, 10_000_000, 100_000_000, 1_000_000_000].map { $0 * step }
    }.sorted() + [10_000_000_000]

    /// The lowest top that the highest reading still fits under.
    static func top(forPeak peak: Double, among tops: [Double]) -> Double {
        tops.first { $0 >= peak } ?? tops.last ?? 1
    }

    public static func speedTop(forPeak peak: Double) -> Double {
        top(forPeak: peak, among: speedTops)
    }

    /// A graph of readings that are each a share of a whole, from 0 to 1.
    public static func shares(_ values: [Double]) -> Trace {
        let top = top(forPeak: values.max() ?? 0, among: shareTops)
        return Trace(values: values.map { min(1, max(0, $0) / top) }, topLabel: Format.percent(top))
    }

    /// A graph of speeds in bytes a second.
    public static func speeds(_ values: [Double]) -> Trace {
        let top = speedTop(forPeak: values.max() ?? 0)
        return Trace(values: values.map { min(1, max(0, $0) / top) }, topLabel: Format.speed(top))
    }
}
