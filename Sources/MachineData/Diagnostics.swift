import AppKit
import MachineDataCore
import SwiftUI

/// Ways to check the app from a terminal without clicking anything on screen.
enum Diagnostics {
    struct PictureRequest {
        let path: String
        let dark: Bool
        let readings: Int
        /// A menu bar choice to try in the picture, in place of the saved one.
        let choice: ReadoutChoice?
        /// A width to pretend is all the room there is beside the camera cut-out.
        let room: Double?
        /// Whether the panel is drawn with its settings open.
        let settingsOpen: Bool
        /// Whether the readout's picture is left without a stand-in menu bar behind it, to lay over a real one.
        let clearBehindReadout: Bool
        /// A grey, from 0 to 255, to stand behind the panel in place of the plain window colour.
        /// The real panel sits on a see-through material, which takes its tone from whatever is behind it.
        let backdropGrey: Double?
        /// Made-up readings to draw in place of this Mac's own, so the picture gives nothing away about it.
        let example: ExampleReadings.Scene?
    }

    private static let secondsBetweenReadings = 2.0

    /// `--picture <file.png> [--example calm|working-hard] [--dark] [--readings <count>] [--show processor,memory,heat] [--no-numbers] [--room <points>] [--settings-open] [--clear-behind-readout] [--backdrop <0 to 255>]`
    static func pictureRequest(from options: [String]) -> PictureRequest? {
        func value(after flag: String) -> String? {
            options.firstIndex(of: flag).flatMap { options.indices.contains($0 + 1) ? options[$0 + 1] : nil }
        }
        guard options.contains("--picture") else { return nil }
        guard let path = value(after: "--picture"), path.lowercased().hasSuffix(".png") else {
            stop("--picture writes a PNG picture, so it needs a file name ending in .png. Nothing was written.")
        }
        var example: ExampleReadings.Scene?
        if options.contains("--example") {
            example = value(after: "--example").flatMap(ExampleReadings.Scene.init(rawValue:))
            if example == nil {
                let scenes = ExampleReadings.Scene.allCases.map(\.rawValue).joined(separator: " or ")
                stop("--example needs the name of the example readings to draw: \(scenes). Nothing was written.")
            }
        }
        let choice = value(after: "--show").map {
            ReadoutChoice(storedNames: $0.split(separator: ",").map(String.init), showsNumbers: !options.contains("--no-numbers"))
        }
        return PictureRequest(
            path: path,
            dark: options.contains("--dark"),
            readings: max(3, value(after: "--readings").flatMap(Int.init) ?? 3),
            choice: choice,
            room: value(after: "--room").flatMap(Double.init),
            settingsOpen: options.contains("--settings-open"),
            clearBehindReadout: options.contains("--clear-behind-readout"),
            backdropGrey: value(after: "--backdrop").flatMap(Double.init),
            example: example
        )
    }

    /// Says what was wrong with the options and ends, so a mistyped option never draws something other than what was asked for.
    private static func stop(_ problem: String) -> Never {
        FileHandle.standardError.write(Data("\(problem)\n".utf8))
        exit(64)
    }

    /// Prints every word the panel would show, after enough readings to measure the apps.
    @MainActor
    static func printReadings() async {
        let model = MachineModel()
        await take(3, with: model)

        let identity = model.identity
        print("\(identity.shortModel) | \(identity.chip) · \(Format.memory(identity.memoryBytes)) memory · \(identity.systemVersion)")
        print("restarted \(Format.duration(since: identity.startedAt, now: model.now)) ago")
        print("Menu bar: \(ReadoutContent.words(for: ReadoutSettings().choice, rows: model.rows))")
        for strain in model.strains {
            print("STRAIN: \(strain.headline)\(strain.cause.map { " | \([strain.app, $0].compactMap { $0 }.joined(separator: " "))" } ?? "")")
        }
        for row in model.rows {
            print("\(row.part.name)\(row.strainWords.map { " (\($0))" } ?? ""): \(row.reading)")
            for fact in row.facts {
                print("  \(fact.label): \(fact.value)")
            }
            if row.part == .processor {
                for group in identity.coreGroups {
                    print("  \(group.cores.count) \(group.name) cores")
                }
                for app in model.busiestApps {
                    print("  \(app.name): \(Format.cores(app.cores))")
                }
            }
            if row.part == .memory {
                for app in model.appsHoldingMemory {
                    print("  \(app.name): \(Format.memory(app.memoryBytes))")
                }
            }
        }
    }

    /// Draws the panel into a picture file, with the readings it has at that moment,
    /// and the menu bar readout, four times life size, into a second file beside it.
    @MainActor
    static func takePicture(_ request: PictureRequest, model: MachineModel, login: LoginSetting, readout: ReadoutSettings) async {
        if let example = request.example {
            model.panelIsOpen = true
            model.show(ExampleReadings.snapshots(example, count: MachineModel.readingsKept))
        } else {
            await take(request.readings, with: model)
        }

        let form = ReadoutFit.form(for: readout.choice, room: request.room) { Double(MenuBarReadout.width(of: $0)) }
        readout.showing = form
        let drawing = MenuBarReadout.Drawing(
            items: ReadoutContent.items(for: form, rows: model.rows),
            strainElsewhere: ReadoutContent.strainElsewhere(than: form, rows: model.rows),
            onDarkMenuBar: request.dark
        )
        let readoutFile = URL(fileURLWithPath: request.path).deletingPathExtension().appendingPathExtension("readout.png")
        save(enlarged(MenuBarReadout.image(for: drawing), onDarkMenuBar: request.dark, clearBehind: request.clearBehindReadout), to: readoutFile)

        let content = PanelView(model: model, login: login, readout: readout, startsWithSettingsOpen: request.settingsOpen, quit: {})
            .background(request.backdropGrey.map { Color(white: min(255, max(0, $0)) / 255) } ?? Color(nsColor: .windowBackgroundColor))
        let host = NSHostingView(rootView: content)
        let window = NSWindow(contentRect: NSRect(origin: .zero, size: host.fittingSize), styleMask: [.borderless], backing: .buffered, defer: false)
        window.appearance = NSAppearance(named: request.dark ? .darkAqua : .aqua)
        window.contentView = host
        host.layoutSubtreeIfNeeded()

        let bounds = host.bounds
        guard let picture = bitmap(width: bounds.width, height: bounds.height, scale: 2) else {
            FileHandle.standardError.write(Data("Could not make a picture of that size.\n".utf8))
            return
        }
        host.cacheDisplay(in: bounds, to: picture)
        save(picture, to: URL(fileURLWithPath: request.path))
    }

    /// The readout as it would look on a light or a dark menu bar, with a little of the bar around it.
    /// A calm readout is a template, which macOS would colour; here it is coloured by hand.
    @MainActor
    private static func enlarged(_ readout: NSImage, onDarkMenuBar: Bool, clearBehind: Bool) -> NSBitmapImageRep? {
        let edge: CGFloat = clearBehind ? 0 : 8
        let size = NSSize(width: readout.size.width + edge * 2, height: readout.size.height + edge * 2)
        guard let picture = bitmap(width: size.width, height: size.height, scale: 4),
              let context = NSGraphicsContext(bitmapImageRep: picture)
        else { return nil }
        let whole = NSRect(origin: .zero, size: size)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = context
        readout.draw(in: NSRect(x: edge, y: edge, width: readout.size.width, height: readout.size.height))
        if readout.isTemplate, onDarkMenuBar {
            NSColor.white.setFill()
            whole.fill(using: .sourceAtop)
        }
        if !clearBehind {
            NSColor(rgb: onDarkMenuBar ? 0x2A2A2C : 0xE9E9EB).setFill()
            whole.fill(using: .destinationOver)
        }
        NSGraphicsContext.restoreGraphicsState()
        return picture
    }

    private static func bitmap(width: CGFloat, height: CGFloat, scale: CGFloat) -> NSBitmapImageRep? {
        let picture = NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: Int(width * scale), pixelsHigh: Int(height * scale),
            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
            colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
        )
        picture?.size = NSSize(width: width, height: height)
        return picture
    }

    private static func save(_ picture: NSBitmapImageRep?, to file: URL) {
        do {
            guard let data = picture?.representation(using: .png, properties: [:]) else {
                throw CocoaError(.fileWriteUnknown)
            }
            try data.write(to: file)
        } catch {
            FileHandle.standardError.write(Data("Could not save \(file.path): \(error.localizedDescription)\n".utf8))
        }
    }

    @MainActor
    private static func take(_ readings: Int, with model: MachineModel) async {
        model.panelIsOpen = true
        for reading in 0..<readings {
            if reading > 0 {
                try? await Task.sleep(for: .seconds(secondsBetweenReadings))
            }
            await model.read()
        }
    }
}
