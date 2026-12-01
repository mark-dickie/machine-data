import Foundation
import Testing
@testable import MachineDataCore

/// The steadied view of a run that the app judges strain on: the average of its last five readings.
private func evidence(from run: [Snapshot], identity: MachineIdentity) -> StrainEvidence {
    let recent = run.suffix(5)
    func mean(_ value: (Snapshot) -> Double) -> Double {
        recent.map(value).reduce(0, +) / Double(recent.count)
    }
    let last = run[run.count - 1]
    return StrainEvidence(
        processorBusy: mean { $0.processor.overall },
        graphicsBusy: mean { $0.graphics?.busy ?? 0 },
        memory: last.memory,
        storage: last.storage,
        battery: last.power.battery,
        heat: last.heat,
        apps: last.apps ?? [],
        coreCount: identity.coreCount
    )
}

@Suite("given the made-up readings used to draw pictures of the app")
struct GivenExampleReadings {
    static let identity = ExampleReadings.identity()

    @Suite("when a calm Mac is drawn")
    struct WhenCalm {
        let run = ExampleReadings.snapshots(.calm, count: 60)

        @Test("then no part is under strain")
        func noStrain() {
            #expect(StrainRules.strains(in: evidence(from: run, identity: GivenExampleReadings.identity)).isEmpty)
        }

        @Test("then every reading reports each core of the made-up Mac, as a share between nothing and all of it")
        func cores() {
            #expect(run.count == 60)
            #expect(run.allSatisfy { $0.processor.cores.count == GivenExampleReadings.identity.coreCount })
            #expect(run.allSatisfy { $0.processor.cores.allSatisfy { (0...1).contains($0) } })
        }

        @Test("then the readings move from one to the next, so the graphs are not flat lines")
        func moves() {
            let shares = run.map(\.processor.overall)
            #expect(Set(shares.map { ($0 * 1000).rounded() }).count > 10)
        }

        @Test("then the same picture comes out however often it is drawn")
        func repeatable() {
            let again = ExampleReadings.snapshots(.calm, count: 60)
            #expect(run.map(\.processor) == again.map(\.processor))
            #expect(run.map(\.heat) == again.map(\.heat))
            #expect(run.map(\.network) == again.map(\.network))
        }
    }

    @Suite("when a Mac working hard is drawn")
    struct WhenWorkingHard {
        let run = ExampleReadings.snapshots(.workingHard, count: 60)

        @Test("then the processor is the one part under strain, and the busiest app is named as the cause")
        func processorStrain() throws {
            let strains = StrainRules.strains(in: evidence(from: run, identity: GivenExampleReadings.identity))
            #expect(strains.map(\.part) == [.processor])
            let strain = try #require(strains.first)
            #expect(strain.level == .workingHard)
            #expect(strain.app == "Xcode")
            #expect(strain.cause == "is using 14.2 of 18 cores")
        }

        @Test("then the run starts calm and climbs, so the graph shows the strain arriving")
        func climbs() {
            #expect(run[0].processor.overall < 0.25)
            #expect(run[59].processor.overall > 0.8)
        }

        @Test("then a short run is at the full level throughout, so even three readings show the strain")
        func shortRun() {
            let short = ExampleReadings.snapshots(.workingHard, count: 3)
            let strains = StrainRules.strains(in: evidence(from: short, identity: GivenExampleReadings.identity))
            #expect(strains.map(\.part) == [.processor])
        }
    }

    @Suite("when any run is drawn")
    struct WhenAnyRun {
        @Test("then every reading is a believable one for the made-up Mac", arguments: ExampleReadings.Scene.allCases)
        func believable(scene: ExampleReadings.Scene) throws {
            let identity = GivenExampleReadings.identity
            for snapshot in ExampleReadings.snapshots(scene, count: 60) {
                #expect(snapshot.processor.cores.count == identity.coreCount)
                let memory = try #require(snapshot.memory)
                #expect(memory.totalBytes == identity.memoryBytes)
                #expect(memory.usedBytes <= memory.totalBytes)
                let storage = try #require(snapshot.storage)
                #expect(storage.freeBytes < storage.totalBytes)
                let apps = try #require(snapshot.apps)
                #expect(apps.count >= 3)
                #expect(apps.allSatisfy { $0.cores >= 0 && $0.cores <= Double(identity.coreCount) })
                #expect(snapshot.heat.fans.count == 2)
                #expect(snapshot.power.battery != nil)
            }
        }

        @Test("then a scene can be asked for by the name used on the command line", arguments: ["calm", "working-hard"])
        func named(name: String) {
            #expect(ExampleReadings.Scene(rawValue: name) != nil)
        }
    }
}
