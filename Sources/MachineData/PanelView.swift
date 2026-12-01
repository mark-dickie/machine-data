import MachineDataCore
import SwiftUI

/// The panel: one tile for each part of the Mac, each leading with its own figure.
struct PanelView: View {
    let model: MachineModel
    let login: LoginSetting
    let readout: ReadoutSettings
    /// Set when drawing a picture of the app with its settings already open.
    var startsWithSettingsOpen = false
    let quit: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.tileGap) {
            HeaderView(identity: model.identity, now: model.now)
            if !model.strains.isEmpty {
                StrainNotice(strains: model.strains)
            }
            if model.rows.isEmpty {
                Text("Taking the first reading…")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 2)
            } else {
                tiles
            }
            FooterView(login: login, readout: readout, startsOpen: startsWithSettingsOpen, quit: quit)
        }
        .padding(.horizontal, Theme.edge)
        .padding(.top, 14)
        .padding(.bottom, Theme.edge)
        .frame(width: Theme.panelWidth)
    }

    @ViewBuilder private var tiles: some View {
        if let row = model.row(.processor), let processor = model.snapshot?.processor {
            ProcessorTile(
                row: row,
                trace: model.traces[.processor],
                cores: processor.cores,
                groups: model.identity.coreGroups,
                apps: model.busiestApps,
                appsAreMeasured: model.appsAreMeasured
            )
        }
        if let row = model.row(.memory), let memory = model.snapshot?.memory {
            MemoryTile(row: row, memory: memory, apps: model.appsHoldingMemory, appsAreMeasured: model.appsAreMeasured)
        }
        let halves = [Part.graphics, .network, .storage, .power].compactMap { model.row($0) }
        ForEach(Array(stride(from: 0, to: halves.count, by: 2)), id: \.self) { first in
            HStack(alignment: .top, spacing: Theme.tileGap) {
                ForEach(halves[first..<min(first + 2, halves.count)]) { row in
                    HalfTile(row: row, trace: model.traces[row.part])
                }
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        if let row = model.row(.heat) {
            HeatTile(row: row)
        }
    }
}

private struct HeaderView: View {
    let identity: MachineIdentity
    let now: Date

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(alignment: .firstTextBaseline) {
                Text(identity.shortModel)
                    .font(.system(size: 13, weight: .semibold))
                Spacer(minLength: 8)
                Text(PanelContent.sinceRestart(identity.startedAt, now: now))
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
            Text("\(identity.chip) · \(Format.memory(identity.memoryBytes)) memory · \(identity.systemVersion)")
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
        }
        .lineLimit(1)
        .padding(.horizontal, 2)
        .padding(.bottom, 4)
        .accessibilityElement(children: .combine)
    }
}

/// Says in words which part is straining and what is causing it. It is the only warm block on the panel.
private struct StrainNotice: View {
    let strains: [Strain]

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            ForEach(strains) { strain in
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    StrainMark(level: strain.level, size: 13)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(strain.headline)
                            .font(.system(size: 13, weight: .semibold))
                        if let cause = strain.cause {
                            causeLine(app: strain.app, cause: cause)
                                .font(.system(size: 12))
                                .foregroundStyle(.primary.opacity(0.8))
                        }
                    }
                }
                .accessibilityElement(children: .combine)
            }
        }
        .padding(.horizontal, Theme.tilePadding)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(tint.opacity(fill), in: RoundedRectangle(cornerRadius: Theme.tileRadius, style: .continuous))
    }

    /// Yellow is paler than red, so it needs a stronger wash to stand out as far.
    private var fill: Double {
        strains.contains { $0.level == .atLimit } ? 0.36 : 0.5
    }

    /// The app's name is set heavier than the words after it, so a name like "yes" or "make" reads as a name.
    private func causeLine(app: String?, cause: String) -> Text {
        guard let app else { return Text(cause) }
        return Text(app).fontWeight(.semibold) + Text(" \(cause)")
    }

    private var tint: Color {
        let worst = strains.map(\.level).max() ?? .calm
        return Theme.strain(worst).map { Color(nsColor: $0) } ?? .clear
    }
}

/// The top line of a tile: the part's symbol and name at the left, its figure at the right.
private struct TileHeading: View {
    let row: PartRow
    var figureSize: CGFloat = 17
    var figureWeight: Font.Weight = .semibold
    var noteSize: CGFloat = 11.5
    var showsStrainWords = true
    /// The processor's tall figure would pull its title down the tile, so that title sits at the top instead.
    var alignment: VerticalAlignment = .firstTextBaseline

    var body: some View {
        HStack(alignment: alignment, spacing: 6) {
            TileTitle(row: row, showsStrainWords: showsStrainWords)
            Spacer(minLength: 6)
            Figure(row: row, size: figureSize, weight: figureWeight, noteSize: noteSize)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel([row.part.name, row.strainWords, row.reading].compactMap { $0 }.joined(separator: ", "))
    }
}

private struct TileTitle: View {
    let row: PartRow
    let showsStrainWords: Bool

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 5) {
            Image(systemName: row.part.symbol)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(.secondary)
                .frame(width: 15)
                .accessibilityHidden(true)
            Text(row.part.name)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.secondary)
            if let words = row.strainWords {
                StrainMark(level: row.strain, size: 11)
                if showsStrainWords {
                    Text(words)
                        .font(.system(size: 11.5, weight: .medium))
                }
            }
        }
        .lineLimit(1)
    }
}

/// A part's reading as its tile leads with it: the number set large, the words that complete it set small.
private struct Figure: View {
    let row: PartRow
    let size: CGFloat
    let weight: Font.Weight
    let noteSize: CGFloat

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: row.figureNote == "%" ? 1 : 3) {
            Text(row.figure)
                .font(.system(size: size, weight: weight))
                .monospacedDigit()
            Text(row.figureNote)
                .font(.system(size: noteSize, weight: .medium))
                .foregroundStyle(.secondary)
        }
        .lineLimit(1)
    }
}

private struct ProcessorTile: View {
    let row: PartRow
    let trace: Trace?
    let cores: [Double]
    let groups: [CoreGroup]
    let apps: [AppUsage]
    let appsAreMeasured: Bool

    /// Each app's bar is its share of the cores now in use, so the bars show who is using what is being used.
    private var coresInUse: Double { cores.reduce(0, +) }

    var body: some View {
        Tile {
            TileHeading(row: row, figureSize: Theme.leadingFigureSize, figureWeight: .bold, noteSize: 18, alignment: .top)
            if let trace {
                TraceChart(trace: trace, height: 60, describes: "How busy the processor has been")
                    .padding(.horizontal, -Theme.tilePadding)
                    .padding(.top, 6)
            }
            CoreMeters(cores: cores, groups: groups)
                .padding(.top, 10)
            AppRows(
                apps: apps,
                areMeasured: appsAreMeasured,
                waiting: "Measuring which apps are busiest…",
                level: { $0.cores / max(coresInUse, 0.1) },
                value: { Format.cores($0.cores) }
            )
            .padding(.top, 10)
        }
    }
}

private struct MemoryTile: View {
    let row: PartRow
    let memory: MemoryReading
    let apps: [AppUsage]
    let appsAreMeasured: Bool

    private var segments: [(name: String, bytes: UInt64, tint: Color)] {
        [
            ("Apps", memory.appBytes, Theme.data),
            ("macOS", memory.systemBytes, Theme.memorySystem),
            ("Compressed", memory.compressedBytes, Theme.memoryCompressed),
        ]
    }

    var body: some View {
        Tile {
            TileHeading(row: row)
            bar
                .padding(.top, 11)
            HStack(spacing: 12) {
                ForEach(segments, id: \.name) { segment in
                    HStack(spacing: 4) {
                        Circle().fill(segment.tint).frame(width: 6, height: 6)
                        Text("\(segment.name) \(Format.memory(segment.bytes))")
                            .font(.system(size: 10.5))
                            .foregroundStyle(.secondary)
                            .monospacedDigit()
                    }
                    .accessibilityElement(children: .combine)
                }
            }
            .lineLimit(1)
            .padding(.top, 6)
            AppRows(
                apps: apps,
                areMeasured: appsAreMeasured,
                waiting: "Measuring which apps hold the most…",
                level: { Double($0.memoryBytes) / Double(max(1, memory.usedBytes)) },
                value: { Format.memory($0.memoryBytes) }
            )
            .padding(.top, 10)
            Theme.hairline
                .frame(height: 1)
                .padding(.top, 10)
            HStack(alignment: .top, spacing: 16) {
                ForEach(row.facts) { fact in
                    KeyValueRow(label: fact.label, value: fact.value)
                }
            }
            .padding(.top, 9)
        }
    }

    /// The whole bar is the Mac's memory; each segment is one kind of use, with a gap between neighbours.
    private var bar: some View {
        HStack(spacing: 2) {
            ForEach(segments, id: \.name) { segment in
                segment.tint.frame(width: max(0, Theme.tileInnerWidth * CGFloat(segment.bytes) / CGFloat(max(1, memory.totalBytes)) - 2))
            }
            Theme.emptyTrack
        }
        .frame(height: 8)
        .clipShape(Capsule())
        .accessibilityHidden(true)
    }
}

/// A half-width tile: figure first, then the last two minutes for a part that has a graph,
/// or a level bar for one that does not, then its other readings.
private struct HalfTile: View {
    let row: PartRow
    let trace: Trace?

    var body: some View {
        Tile(fillsHeight: true) {
            TileTitle(row: row, showsStrainWords: false)
            Figure(row: row, size: 19, weight: .semibold, noteSize: 11.5)
                .padding(.top, 8)
            if let trace {
                TraceChart(trace: trace, height: 40, showsMiddleRule: false, describes: row.part == .network ? "Download speed" : "How busy graphics have been")
                    .padding(.horizontal, -Theme.tilePadding)
            } else {
                Meter(level: row.level, tint: Theme.meterTint(row.strain))
                    .padding(.top, 9)
            }
            VStack(spacing: 2) {
                ForEach(row.facts) { fact in
                    KeyValueRow(label: fact.label, value: fact.value)
                }
            }
            .padding(.top, 8)
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel([row.part.name, row.strainWords, row.reading].compactMap { $0 }.joined(separator: ", "))
    }
}

private struct HeatTile: View {
    let row: PartRow

    var body: some View {
        let hot = PanelContent.heatMark
        Tile {
            TileHeading(row: row)
            HStack(alignment: .top, spacing: 0) {
                ForEach(Array(row.facts.enumerated()), id: \.element.id) { index, fact in
                    if index > 0 {
                        Spacer(minLength: 8)
                    }
                    VStack(alignment: .leading, spacing: 1) {
                        Text(fact.label)
                            .font(.system(size: 10))
                            .foregroundStyle(.secondary)
                        Text(fact.value)
                            .font(.system(size: 12))
                            .monospacedDigit()
                    }
                    .lineLimit(1)
                    .fixedSize()
                    .accessibilityElement(children: .combine)
                }
            }
            .padding(.top, 10)
            ZStack(alignment: .leading) {
                Meter(level: row.level, tint: Theme.meterTint(row.strain))
                Color.secondary
                    .frame(width: 1, height: 12)
                    .offset(x: Theme.tileInnerWidth * CGFloat(hot.level))
            }
            .frame(height: 12)
            .padding(.top, 10)
            Text(hot.label)
                .font(.system(size: 9.5))
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .trailing)
                .padding(.trailing, Theme.tileInnerWidth * CGFloat(1 - hot.level) + 4)
                .padding(.top, 1)
        }
    }
}

private struct FooterView: View {
    let login: LoginSetting
    let readout: ReadoutSettings
    let quit: () -> Void
    @State private var settingsOpen: Bool

    init(login: LoginSetting, readout: ReadoutSettings, startsOpen: Bool, quit: @escaping () -> Void) {
        self.login = login
        self.readout = readout
        self.quit = quit
        _settingsOpen = State(initialValue: startsOpen)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.tileGap) {
            if settingsOpen {
                SettingsTile(login: login, readout: readout)
            }
            HStack {
                Button(settingsOpen ? "Close settings" : "Settings") { settingsOpen.toggle() }
                Spacer()
                Button("Quit", action: quit)
            }
            .padding(.horizontal, 2)
            .padding(.top, 4)
        }
    }
}

/// What sits in the menu bar, and whether the app opens at login. The menu bar, just above, changes as each box is ticked.
private struct SettingsTile: View {
    let login: LoginSetting
    let readout: ReadoutSettings

    private static let columns = [
        GridItem(.fixed((Theme.tileInnerWidth - 12) / 2), spacing: 12, alignment: .leading),
        GridItem(.fixed((Theme.tileInnerWidth - 12) / 2), alignment: .leading),
    ]

    var body: some View {
        Tile {
            Text("Show in the menu bar")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.secondary)
            Group {
                LazyVGrid(columns: Self.columns, alignment: .leading, spacing: 6) {
                    ForEach(Part.allCases, id: \.self) { part in
                        Toggle(part.name, isOn: Binding(get: { readout.choice.shows(part) }, set: { readout.set(part, shown: $0) }))
                            .disabled(!readout.choice.canHide(part))
                            .help(readout.choice.canHide(part) ? "" : "The menu bar keeps at least one, so there is always something to click.")
                    }
                }
                .padding(.top, 9)
                Toggle("Numbers beside the bars", isOn: Binding(get: { readout.choice.showsNumbers }, set: { readout.setShowsNumbers($0) }))
                    .padding(.top, 6)
            }
            .toggleStyle(.checkbox)
            if let note = readout.note {
                Text(note)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 6)
            }
            Theme.hairline
                .frame(height: 1)
                .padding(.top, 10)
            Toggle("Open at login", isOn: Binding(get: { login.isOn }, set: { login.set($0) }))
                .toggleStyle(.switch)
                .padding(.top, 9)
            if let problem = login.problem {
                Text(problem)
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 6)
            }
        }
        .controlSize(.small)
        .font(.system(size: 12))
    }
}
