import Foundation

/// Every figure the app shows is turned into words here, so one reading always reads the same way.
public enum Format {
    private static let locale = Locale(identifier: "en_AU")

    private static func number(_ value: Double, decimals: Int) -> String {
        value.formatted(.number.precision(.fractionLength(decimals)).grouping(.automatic).locale(locale))
    }

    public static func percent(_ fraction: Double) -> String {
        "\(whole(min(1, max(0, fraction)) * 100))%"
    }

    /// Memory is counted in steps of 1,024, the way macOS counts it.
    public static func memory(_ bytes: UInt64) -> String {
        let megabytes = Double(bytes) / 1_048_576
        if megabytes < 1 { return "\(whole(Double(bytes) / 1024)) KB" }
        if megabytes < 1000 { return "\(whole(megabytes)) MB" }
        return "\(trimmed(megabytes / 1024)) GB"
    }

    /// Storage is counted in steps of 1,000, the way drives are sold.
    public static func storage(_ bytes: UInt64) -> String {
        let gigabytes = Double(bytes) / 1_000_000_000
        if gigabytes < 1 { return "\(whole(Double(bytes) / 1_000_000)) MB" }
        if gigabytes < 1000 { return "\(whole(gigabytes)) GB" }
        return "\(trimmed(gigabytes / 1000)) TB"
    }

    public static func speed(_ bytesPerSecond: Double) -> String {
        let kilobytes = max(0, bytesPerSecond) / 1000
        if kilobytes < 1000 { return "\(whole(kilobytes)) KB/s" }
        let megabytes = kilobytes / 1000
        if megabytes < 100 { return "\(number(megabytes, decimals: 1)) MB/s" }
        if megabytes < 1000 { return "\(whole(megabytes)) MB/s" }
        return "\(number(megabytes / 1000, decimals: 1)) GB/s"
    }

    public static func oneDecimal(_ value: Double) -> String {
        number(max(0, value), decimals: 1)
    }

    public static func cores(_ cores: Double) -> String {
        "\(oneDecimal(cores)) cores"
    }

    public static func degrees(_ celsius: Double) -> String {
        "\(whole(celsius))°"
    }

    public static func fanSpeed(_ rpm: Double) -> String {
        "\(number(max(0, rpm), decimals: 0)) rpm"
    }

    public static func watts(_ watts: Double) -> String {
        watts < 10 ? "\(number(max(0, watts), decimals: 1)) W" : "\(whole(watts)) W"
    }

    /// "37 min", "4 h 05 min", "3 days 2 h".
    public static func duration(minutes: Int) -> String {
        let minutes = max(0, minutes)
        if minutes < 60 { return "\(minutes) min" }
        let hours = minutes / 60
        if hours < 24 { return "\(hours) h \(String(format: "%02d", minutes % 60)) min" }
        let days = hours / 24
        return "\(days) \(days == 1 ? "day" : "days") \(hours % 24) h"
    }

    public static func duration(since start: Date, now: Date) -> String {
        duration(minutes: Int(now.timeIntervalSince(start) / 60))
    }

    /// One decimal place, dropped when it would be ".0": 41.2, 64.
    /// A reading as a whole number. One that is not a real number counts as nothing, and one beyond counting is held
    /// at the largest figure that can be shown, so no reading can stop the app.
    public static func whole(_ value: Double) -> Int {
        value.isFinite ? Int(max(-1e15, min(1e15, value)).rounded()) : 0
    }

    private static func trimmed(_ value: Double) -> String {
        let rounded = (value * 10).rounded() / 10
        return rounded == rounded.rounded() ? number(rounded, decimals: 0) : number(rounded, decimals: 1)
    }
}
