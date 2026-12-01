import Foundation
import MachineDataCore
import Observation

/// Holds the latest reading of the Mac and everything the screen shows about it.
@MainActor
@Observable
final class MachineModel {
    static let secondsBetweenReadings = 2.0
    static let readingsKept = 60
    /// Strain is judged on the last ten seconds, so one busy moment does not raise an alarm.
    static let readingsSteadied = 5
    static let appsListed = 3
    /// A full power bar is the most the largest charger this Mac has used can give, so the bar means the same
    /// on battery as on the charger. Until a charger has been seen, a full bar is this many watts.
    private static let fullPowerBarBeforeAnyCharger = 100.0
    private static let largestChargerKey = "largestChargerWatts"

    let identity: MachineIdentity
    private(set) var snapshot: Snapshot?
    private(set) var rows: [PartRow] = []
    private(set) var strains: [Strain] = []
    private(set) var busiestApps: [AppUsage] = []
    private(set) var appsHoldingMemory: [AppUsage] = []
    private(set) var appsAreMeasured = false
    private(set) var traces: [Part: Trace] = [:]
    private(set) var now = Date()

    /// Opening the panel lists the running programs at once, so the apps can be shown by the next reading or the one after.
    var panelIsOpen = false {
        didSet {
            guard panelIsOpen, !oldValue else { return }
            Task { await sampler.startMeasuringApps() }
        }
    }

    @ObservationIgnored var onReading: (() -> Void)?
    @ObservationIgnored private let sampler = MachineSampler()
    @ObservationIgnored private var histories: [Part: History] = [:]
    @ObservationIgnored private var apps: [AppUsage] = []
    @ObservationIgnored private var largestChargerWatts: Double
    /// Off when the readings are examples, so a picture of the app leaves this Mac's own record alone.
    @ObservationIgnored private let keepsChargerRecord: Bool
    @ObservationIgnored private var loop: Task<Void, Never>?

    init(identity: MachineIdentity = .current(), keepsChargerRecord: Bool = true) {
        self.identity = identity
        self.keepsChargerRecord = keepsChargerRecord
        largestChargerWatts = keepsChargerRecord ? UserDefaults.standard.double(forKey: MachineModel.largestChargerKey) : 0
    }

    /// Shows a prepared run of readings in place of this Mac's own, to draw a picture of the app.
    func show(_ readings: [Snapshot]) {
        for reading in readings {
            take(reading, appsWereWanted: true)
        }
    }

    func row(_ part: Part) -> PartRow? {
        rows.first { $0.part == part }
    }

    func start() {
        guard loop == nil else { return }
        loop = Task { [weak self] in
            while !Task.isCancelled {
                guard let self else { return }
                await self.read()
                try? await Task.sleep(for: .seconds(Self.secondsBetweenReadings))
            }
        }
    }

    /// Apps are measured only while the panel is open: nothing shows them otherwise,
    /// and listing every program costs more than all the other readings together.
    func read() async {
        let wantsApps = panelIsOpen
        let snapshot = await sampler.sample(includingApps: wantsApps)
        take(snapshot, appsWereWanted: wantsApps)
    }

    private func take(_ snapshot: Snapshot, appsWereWanted: Bool) {
        now = Date()
        self.snapshot = snapshot

        if !snapshot.processor.cores.isEmpty {
            record(snapshot.processor.overall, for: .processor)
        }
        if let graphics = snapshot.graphics {
            record(graphics.busy, for: .graphics)
        }
        record(snapshot.network.downBytesPerSecond, for: .network)
        if let charger = snapshot.power.chargerRatingWatts.map(Double.init), charger > largestChargerWatts {
            largestChargerWatts = charger
            if keepsChargerRecord {
                UserDefaults.standard.set(charger, forKey: Self.largestChargerKey)
            }
        }

        if let measured = snapshot.apps {
            apps = measured
            appsAreMeasured = true
        } else if !appsWereWanted {
            apps = []
            appsAreMeasured = false
        }

        let evidence = StrainEvidence(
            processorBusy: history(.processor).average(ofLast: Self.readingsSteadied),
            graphicsBusy: snapshot.graphics == nil ? nil : history(.graphics).average(ofLast: Self.readingsSteadied),
            memory: snapshot.memory,
            storage: snapshot.storage,
            battery: snapshot.power.battery,
            heat: snapshot.heat,
            apps: apps,
            coreCount: identity.coreCount
        )
        let networkScale = TraceScale.speedTop(forPeak: history(.network).highest)
        let scales = PanelScales(
            networkBytesPerSecond: networkScale,
            powerWatts: largestChargerWatts > 0 ? largestChargerWatts : Self.fullPowerBarBeforeAnyCharger
        )

        rows = PanelContent.rows(for: snapshot, evidence: evidence, scales: scales)
        strains = StrainRules.strains(in: evidence)
        busiestApps = PanelContent.busiest(apps, count: Self.appsListed)
        appsHoldingMemory = PanelContent.holdingMostMemory(apps, count: Self.appsListed)
        traces = [
            .processor: TraceScale.shares(history(.processor).values),
            .graphics: TraceScale.shares(history(.graphics).values),
            .network: TraceScale.speeds(history(.network).values),
        ]
        onReading?()
    }

    private func history(_ part: Part) -> History {
        histories[part] ?? History(capacity: Self.readingsKept)
    }

    private func record(_ value: Double, for part: Part) {
        var kept = history(part)
        kept.add(value)
        histories[part] = kept
    }
}
