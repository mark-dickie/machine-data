import MachineDataCore
import SwiftUI

extension Part {
    /// The system symbol that sits beside the part's name on its tile.
    var symbol: String {
        switch self {
        case .processor: "cpu"
        case .graphics: "display"
        case .memory: "memorychip"
        case .storage: "internaldrive"
        case .network: "arrow.up.arrow.down"
        case .power: "bolt"
        case .heat: "thermometer.medium"
        }
    }
}

/// One part's tile: a lighter step of the panel's material, with soft corners.
struct Tile<Content: View>: View {
    /// Set for tiles that sit side by side, so the shorter of a pair grows to match the taller.
    var fillsHeight = false
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 0) { content }
            .padding(Theme.tilePadding)
            .frame(maxWidth: .infinity, maxHeight: fillsHeight ? .infinity : nil, alignment: .topLeading)
            .background(Theme.tile)
            .clipShape(RoundedRectangle(cornerRadius: Theme.tileRadius, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: Theme.tileRadius, style: .continuous).strokeBorder(Theme.tileEdge, lineWidth: 0.5))
            .shadow(color: .black.opacity(0.07), radius: 1, y: 1)
    }
}

/// The last two minutes of one reading, newest at the right, with what the top of the graph means written at its corner.
struct TraceChart: View {
    let trace: Trace
    let height: CGFloat
    /// The tall processor graph has a rule at its middle as well as its top; the short graphs have only the top.
    var showsMiddleRule = true
    let describes: String

    private static let roomForDot: CGFloat = 5
    /// The label sits above the graph's top rule, so a line running along the top never passes through it.
    private static let roomForLabel: CGFloat = 12

    var body: some View {
        Canvas { context, size in
            let top = Self.roomForLabel
            let plot = size.height - top
            for y in [top + 0.5] + (showsMiddleRule ? [(top + plot / 2).rounded() + 0.5] : []) {
                var rule = Path()
                rule.move(to: CGPoint(x: 0, y: y))
                rule.addLine(to: CGPoint(x: size.width, y: y))
                context.stroke(rule, with: .color(Theme.hairline), lineWidth: 1)
            }
            guard trace.values.count > 1 else { return }

            let right = size.width - Self.roomForDot
            let step = right / CGFloat(MachineModel.readingsKept - 1)
            let left = right - step * CGFloat(trace.values.count - 1)
            let points = trace.values.enumerated().map { index, value in
                CGPoint(x: left + step * CGFloat(index), y: size.height - 1 - (plot - 2) * CGFloat(min(1, max(0, value))))
            }
            var line = Path()
            line.addLines(points)
            var area = line
            area.addLine(to: CGPoint(x: right, y: size.height))
            area.addLine(to: CGPoint(x: left, y: size.height))
            area.closeSubpath()

            let wash = Gradient(colors: [Theme.data.opacity(0.34), Theme.data.opacity(0.03)])
            context.fill(area, with: .linearGradient(wash, startPoint: CGPoint(x: 0, y: top), endPoint: CGPoint(x: 0, y: size.height)))
            context.stroke(line, with: .color(Theme.data), style: StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round))
            if let newest = points.last {
                context.fill(Path(ellipseIn: CGRect(x: newest.x - 4.5, y: newest.y - 4.5, width: 9, height: 9)), with: .color(Theme.dotRing))
                context.fill(Path(ellipseIn: CGRect(x: newest.x - 3, y: newest.y - 3, width: 6, height: 6)), with: .color(Theme.data))
            }
        }
        .frame(height: height)
        .overlay(alignment: .topTrailing) {
            Text(trace.topLabel)
                .font(.system(size: 9.5))
                .monospacedDigit()
                .foregroundStyle(.secondary)
                .padding(.trailing, 7)
        }
        .accessibilityElement()
        .accessibilityLabel("\(describes) over the last two minutes. The top of the graph is \(trace.topLabel).")
    }
}

/// A horizontal bar filled as far as its reading goes.
struct Meter: View {
    let level: Double
    var height: CGFloat = Theme.barHeight
    var tint: Color = Theme.data

    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                Theme.emptyTrack
                tint.frame(width: geometry.size.width * CGFloat(min(1, max(0, level))))
            }
        }
        .frame(height: height)
        .clipShape(Capsule())
        .accessibilityHidden(true)
    }
}

/// One upright bar per core, in the groups macOS sorts its cores into.
struct CoreMeters: View {
    let cores: [Double]
    let groups: [CoreGroup]

    private static let barGap: CGFloat = 2
    private static let groupGap: CGFloat = 10
    private static let barHeight: CGFloat = 12

    private var barWidth: CGFloat {
        let count = CGFloat(max(1, cores.count))
        let gaps = Self.barGap * (count - CGFloat(groups.count)) + Self.groupGap * CGFloat(max(0, groups.count - 1))
        return max(2, (Theme.tileInnerWidth - gaps) / count)
    }

    var body: some View {
        HStack(alignment: .top, spacing: Self.groupGap) {
            ForEach(groups, id: \.cores.lowerBound) { group in
                VStack(alignment: .leading, spacing: 3) {
                    HStack(alignment: .bottom, spacing: Self.barGap) {
                        ForEach(Array(group.cores), id: \.self) { core in
                            bar(level: core < cores.count ? cores[core] : 0)
                        }
                    }
                    Text(caption(for: group))
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .fixedSize()
                }
            }
        }
        .accessibilityElement()
        .accessibilityLabel(spoken)
    }

    private func bar(level: Double) -> some View {
        ZStack(alignment: .bottom) {
            Theme.emptyTrack
            Theme.data.frame(height: Self.barHeight * CGFloat(min(1, max(0, level))))
        }
        .frame(width: barWidth, height: Self.barHeight)
        .clipShape(RoundedRectangle(cornerRadius: 2, style: .continuous))
    }

    private func caption(for group: CoreGroup) -> String {
        group.name.isEmpty ? "\(group.cores.count) cores" : "\(group.cores.count) \(group.name) cores"
    }

    private var spoken: String {
        groups.map { group in
            let busy = group.cores.map { $0 < cores.count ? cores[$0] : 0 }
            let average = busy.isEmpty ? 0 : busy.reduce(0, +) / Double(busy.count)
            return "\(caption(for: group)), \(Format.percent(average)) busy"
        }
        .joined(separator: "; ")
    }
}

/// A caution triangle for working hard, a red octagon for at its limit: the shape changes with the level, not only the colour.
struct StrainMark: View {
    let level: StrainLevel
    var size: CGFloat = 12

    var body: some View {
        if let tint = Theme.strain(level) {
            Image(systemName: level == .atLimit ? "exclamationmark.octagon.fill" : "exclamationmark.triangle.fill")
                .symbolRenderingMode(.palette)
                .foregroundStyle(level == .atLimit ? Color.white : Color.black, Color(nsColor: tint))
                .font(.system(size: size, weight: .semibold))
                .accessibilityHidden(true)
        }
    }
}

/// A name on the left and its reading on the right.
struct KeyValueRow: View {
    let label: String
    let value: String

    var body: some View {
        HStack(spacing: 6) {
            Text(label)
                .foregroundStyle(.secondary)
            Spacer(minLength: 2)
            Text(value)
                .monospacedDigit()
        }
        .font(.system(size: 11))
        .lineLimit(1)
        .accessibilityElement(children: .combine)
    }
}

/// The three apps using the most of something, each with a small meter in one column and its amount in another,
/// or a line saying they are still being measured.
struct AppRows: View {
    let apps: [AppUsage]
    let areMeasured: Bool
    let waiting: String
    let level: (AppUsage) -> Double
    let value: (AppUsage) -> String

    private static let rowHeight: CGFloat = 14
    private static let rowGap: CGFloat = 5

    var body: some View {
        VStack(spacing: Self.rowGap) {
            if areMeasured {
                ForEach(apps) { app in
                    HStack(spacing: 10) {
                        Text(app.name)
                            .truncationMode(.middle)
                        Spacer(minLength: 2)
                        Meter(level: level(app), height: 4)
                            .frame(width: 70)
                        Text(value(app))
                            .foregroundStyle(.secondary)
                            .monospacedDigit()
                            .frame(width: 62, alignment: .trailing)
                    }
                    .frame(height: Self.rowHeight)
                    .accessibilityElement(children: .combine)
                }
            } else {
                Text(waiting)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .font(.system(size: 11.5))
        .lineLimit(1)
        .frame(height: Self.rowHeight * CGFloat(MachineModel.appsListed) + Self.rowGap * CGFloat(MachineModel.appsListed - 1), alignment: .top)
    }
}
