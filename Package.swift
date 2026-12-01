// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "MachineData",
    platforms: [.macOS(.v14)],
    targets: [
        .target(
            name: "CMachineReadings",
            linkerSettings: [.linkedFramework("IOKit"), .linkedFramework("CoreFoundation")]
        ),
        .target(
            name: "MachineDataCore",
            dependencies: ["CMachineReadings"],
            linkerSettings: [.linkedFramework("SystemConfiguration")]
        ),
        .executableTarget(name: "MachineData", dependencies: ["MachineDataCore"]),
        .testTarget(name: "MachineDataCoreTests", dependencies: ["MachineDataCore"]),
    ]
)
