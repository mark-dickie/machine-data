import CMachineReadings
import Foundation

enum SystemValue {
    static func text(_ name: String) -> String? {
        var size = 0
        guard sysctlbyname(name, nil, &size, nil, 0) == 0, size > 0 else { return nil }
        var buffer = [CChar](repeating: 0, count: size)
        guard sysctlbyname(name, &buffer, &size, nil, 0) == 0 else { return nil }
        return CText.string(in: buffer)
    }

    static func whole(_ name: String) -> Int? {
        var value: Int32 = 0
        var size = MemoryLayout<Int32>.size
        guard sysctlbyname(name, &value, &size, nil, 0) == 0 else { return nil }
        return Int(value)
    }

    static func startTime() -> Date? {
        var time = timeval()
        var size = MemoryLayout<timeval>.size
        guard sysctlbyname("kern.boottime", &time, &size, nil, 0) == 0, time.tv_sec > 0 else { return nil }
        return Date(timeIntervalSince1970: Double(time.tv_sec) + Double(time.tv_usec) / 1_000_000)
    }
}

extension MachineIdentity {
    /// What this Mac is, read once at launch.
    public static func current() -> MachineIdentity {
        var name = [CChar](repeating: 0, count: 128)
        let model = MDProductName(&name, Int32(name.count)) ? CText.string(in: name) : SystemValue.text("hw.model") ?? "Mac"
        let version = ProcessInfo.processInfo.operatingSystemVersion
        return MachineIdentity(
            model: model,
            chip: SystemValue.text("machdep.cpu.brand_string") ?? "",
            memoryBytes: ProcessInfo.processInfo.physicalMemory,
            systemVersion: "macOS \(version.majorVersion).\(version.minorVersion).\(version.patchVersion)",
            startedAt: SystemValue.startTime() ?? Date(),
            coreGroups: coreGroups()
        )
    }

    /// macOS numbers the lower tier of cores first, so the tiers are read from the last to the first.
    static func coreGroups() -> [CoreGroup] {
        let tiers = SystemValue.whole("hw.nperflevels") ?? 0
        var groups: [CoreGroup] = []
        var next = 0
        for tier in (0..<tiers).reversed() {
            guard let count = SystemValue.whole("hw.perflevel\(tier).logicalcpu"), count > 0 else { continue }
            groups.append(CoreGroup(name: SystemValue.text("hw.perflevel\(tier).name") ?? "", cores: next..<(next + count)))
            next += count
        }
        if groups.isEmpty {
            groups = [CoreGroup(name: "", cores: 0..<ProcessInfo.processInfo.activeProcessorCount)]
        }
        return groups
    }
}
