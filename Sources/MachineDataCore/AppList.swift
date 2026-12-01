import Foundation

/// One running program as the system lists it.
public struct ProgramSample: Sendable, Equatable {
    public let id: Int32
    public let processorSeconds: Double
    public let memoryBytes: UInt64
    public let path: String

    public init(id: Int32, processorSeconds: Double, memoryBytes: UInt64, path: String) {
        self.id = id
        self.processorSeconds = processorSeconds
        self.memoryBytes = memoryBytes
        self.path = path
    }
}

public enum AppList {
    /// Reads the output of `ps -A -ww -o pid=,time=,rss=,comm=`.
    public static func samples(fromProgramList text: String) -> [ProgramSample] {
        text.split(separator: "\n").compactMap { line in
            let fields = line.split(separator: " ", maxSplits: 3, omittingEmptySubsequences: true)
            guard fields.count == 4,
                  let id = Int32(fields[0]),
                  let seconds = seconds(fromClock: fields[1]),
                  let kilobytes = UInt64(fields[2])
            else { return nil }
            return ProgramSample(
                id: id,
                processorSeconds: seconds,
                memoryBytes: kilobytes * 1024,
                path: fields[3].trimmingCharacters(in: .whitespaces)
            )
        }
    }

    /// "4:09.95" is four minutes and 9.95 seconds; "1:02:03.5" adds hours.
    static func seconds(fromClock clock: Substring) -> Double? {
        var total = 0.0
        for part in clock.split(separator: ":", omittingEmptySubsequences: false) {
            guard let value = Double(part), value >= 0 else { return nil }
            total = total * 60 + value
        }
        return total
    }

    /// Parts of macOS whose program names say little, under the names people know them by.
    private static let knownAs = [
        "kernel_task": "macOS kernel",
        "mds": "Spotlight",
        "mds_stores": "Spotlight",
        "mdworker": "Spotlight",
        "mdworker_shared": "Spotlight",
    ]

    private static let webAddressEndings: Set<Substring> = ["com", "org", "net", "io", "app", "dev"]

    /// The app a program belongs to: the outermost ".app" on its path, or the program's own name made readable.
    public static func appName(forPath path: String) -> String {
        let parts = path.split(separator: "/")
        if let bundle = parts.first(where: { $0.hasSuffix(".app") }) {
            return String(bundle.dropLast(4))
        }
        var name = parts.last.map(String.init) ?? path
        if name.hasPrefix("-") {
            name.removeFirst()
        }
        return knownAs[name] ?? readable(name)
    }

    /// "com.apple.Virtualization.VirtualMachine" becomes "Virtual Machine": the last word of a name
    /// written like a web address backwards, with spaces put between its joined-up words.
    static func readable(_ name: String) -> String {
        let pieces = name.split(separator: ".", omittingEmptySubsequences: false)
        guard pieces.count >= 3, let first = pieces.first, webAddressEndings.contains(first), let last = pieces.last, !last.isEmpty else {
            return name
        }
        var words = ""
        for character in last {
            if character.isUppercase, let before = words.last, before.isLowercase {
                words.append(" ")
            }
            words.append(character)
        }
        return words
    }

    /// Cores in use and memory held by each app, busiest first.
    /// A program not seen in the earlier reading started since then, so all its processor time counts.
    public static func usage(from earlier: [Int32: ProgramSample], to later: [ProgramSample], over seconds: Double) -> [AppUsage] {
        var processorSeconds: [String: Double] = [:]
        var memory: [String: UInt64] = [:]
        for program in later {
            let app = appName(forPath: program.path)
            var spent = program.processorSeconds
            if let before = earlier[program.id], before.path == program.path, before.processorSeconds <= program.processorSeconds {
                spent -= before.processorSeconds
            }
            processorSeconds[app, default: 0] += spent
            memory[app, default: 0] += program.memoryBytes
        }
        return processorSeconds
            .map { app, spent in
                AppUsage(name: app, cores: seconds > 0 ? spent / seconds : 0, memoryBytes: memory[app] ?? 0)
            }
            .sorted { ($0.cores, $1.name) > ($1.cores, $0.name) }
    }
}
