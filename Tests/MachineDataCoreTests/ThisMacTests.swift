import Foundation
import Testing
@testable import MachineDataCore

@Suite("given this Mac")
struct GivenThisMac {
    @Suite("when it is asked what it is")
    struct WhenAskedWhatItIs {
        let identity = MachineIdentity.current()

        @Test("then it names its model, chip and system")
        func names() {
            #expect(!identity.model.isEmpty)
            #expect(!identity.chip.isEmpty)
            #expect(identity.systemVersion.hasPrefix("macOS "))
        }

        @Test("then its core groups cover every core once, in order")
        func coreGroups() {
            #expect(identity.coreCount == ProcessInfo.processInfo.activeProcessorCount)
            #expect(identity.coreGroups.first?.cores.lowerBound == 0)
            for (group, next) in zip(identity.coreGroups, identity.coreGroups.dropFirst()) {
                #expect(group.cores.upperBound == next.cores.lowerBound)
            }
        }

        @Test("then it started some time before now")
        func startTime() {
            #expect(identity.startedAt < Date())
        }
    }

    @Suite("when two readings are taken a moment apart")
    struct WhenTwoReadingsAreTaken {
        @Test("then every part reports a believable reading")
        func believableReadings() async throws {
            let sampler = MachineSampler()
            _ = await sampler.sample(includingApps: true)
            try await Task.sleep(for: .milliseconds(1100))
            let reading = await sampler.sample(includingApps: true)

            #expect(reading.processor.cores.count == ProcessInfo.processInfo.activeProcessorCount)
            #expect(reading.processor.cores.allSatisfy { (0...1).contains($0) })

            let memory = try #require(reading.memory)
            #expect(memory.totalBytes == ProcessInfo.processInfo.physicalMemory)
            #expect(memory.usedBytes > 0 && memory.usedBytes <= memory.totalBytes)

            let storage = try #require(reading.storage)
            #expect(storage.totalBytes > 0 && storage.freeBytes < storage.totalBytes)
            #expect(storage.readBytesPerSecond >= 0 && storage.writtenBytesPerSecond >= 0)

            #expect(reading.network.downBytesPerSecond >= 0 && reading.network.upBytesPerSecond >= 0)

            let apps = try #require(reading.apps)
            #expect(apps.count > 10)
            #expect(apps.allSatisfy { !$0.name.isEmpty && $0.cores >= 0 })
            #expect(apps.contains { $0.memoryBytes > 0 })
        }

        @Test("then the very first reading has no processor share to report, having nothing to compare with")
        func firstReading() async {
            let first = await MachineSampler().sample(includingApps: false)
            #expect(first.processor.cores.isEmpty)
        }

        @Test("then apps are measured on the first reading taken a second after the programs were listed")
        func appsAfterAHeadStart() async throws {
            let sampler = MachineSampler()
            await sampler.startMeasuringApps()
            let tooSoon = await sampler.sample(includingApps: true)
            try await Task.sleep(for: .milliseconds(1100))
            let measured = await sampler.sample(includingApps: true)
            #expect(tooSoon.apps == nil)
            #expect((measured.apps?.count ?? 0) > 10)
        }

        @Test("then apps are left out when they are not asked for, and the next asked-for reading starts afresh")
        func appsOnlyWhenAsked() async {
            let sampler = MachineSampler()
            let notAsked = await sampler.sample(includingApps: false)
            let firstAsked = await sampler.sample(includingApps: true)
            #expect(notAsked.apps == nil)
            #expect(firstAsked.apps == nil)
        }
    }
}
