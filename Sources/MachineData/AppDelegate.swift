import AppKit
import MachineDataCore
import OSLog

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private static let log = Logger(subsystem: "com.cayman.machinedata", category: "readout")
    /// macOS moves the readout a moment after its picture changes width, so its place is looked at again.
    private static let secondLookDelay = 0.4
    /// The space macOS puts around the readout's picture is small; anything else means its place is out of date.
    private static let believablePadding = 0.0...40.0

    private let model: MachineModel
    private let login: LoginSetting
    private let readout: ReadoutSettings
    private let picture: Diagnostics.PictureRequest?
    private var statusItem: NSStatusItem?
    private var panel: PanelController?
    private var panelSignals: AnyObject?
    private var menuBarOpensPanel = false
    private var room = ReadoutRoom()
    private var allowedWidth: Double?
    private var drawn: MenuBarReadout.Drawing?
    private var secondLookPending = false

    init(picture: Diagnostics.PictureRequest?) {
        self.picture = picture
        if picture?.example != nil {
            model = MachineModel(identity: ExampleReadings.identity(), keepsChargerRecord: false)
            login = LoginSetting(isOn: false)
            readout = ReadoutSettings(trying: picture?.choice ?? .standard)
        } else {
            model = MachineModel()
            login = LoginSetting()
            readout = picture?.choice.map(ReadoutSettings.init(trying:)) ?? ReadoutSettings()
        }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        if let picture {
            Task {
                await Diagnostics.takePicture(picture, model: model, login: login, readout: readout)
                NSApp.terminate(nil)
            }
            return
        }

        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem = item
        panel = PanelController(
            model: model,
            login: login,
            readout: readout,
            quit: { NSApp.terminate(nil) },
            isOverReadout: { [weak self] point in self?.statusItem?.button?.window?.frame.contains(point) ?? false },
            onClose: { [weak self] in self?.panelClosed() }
        )
        followClicks(on: item)

        model.onReading = { [weak self] in self?.refreshReadout() }
        readout.onChange = { [weak self] in self?.surroundingsChanged() }
        NSWorkspace.shared.notificationCenter.addObserver(
            self, selector: #selector(surroundingsChanged), name: NSWorkspace.didActivateApplicationNotification, object: nil
        )
        NotificationCenter.default.addObserver(
            self, selector: #selector(surroundingsChanged), name: NSApplication.didChangeScreenParametersNotification, object: nil
        )
        refreshReadout()
        model.start()
    }

    /// Opening Machine Data again while it is running shows its panel, since it has no window of its own to bring forward.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        toggle(takingKeyboard: false, askedBy: "opening the app again")
        return false
    }

    // MARK: Showing and closing the panel

    /// macOS 27 says when to show and close the panel. Earlier versions leave it to the readout's own click,
    /// which stays in place in case this Mac's menu bar never speaks up.
    private func followClicks(on item: NSStatusItem) {
        item.button?.target = self
        item.button?.action = #selector(readoutClicked)
        if #available(macOS 27.0, *) {
            let signals = PanelSignals(
                show: { [weak self] in self?.menuBarAsked(toShow: true) },
                close: { [weak self] in self?.menuBarAsked(toShow: false) }
            )
            item.expandedInterfaceDelegate = signals
            panelSignals = signals
        }
    }

    private func menuBarAsked(toShow show: Bool) {
        menuBarOpensPanel = true
        guard let button = statusItem?.button, let panel else { return }
        if show {
            panel.open(below: button, takingKeyboard: true, askedBy: "the menu bar")
        } else {
            panel.close(askedBy: "the menu bar")
        }
    }

    /// Once the menu bar has shown it is in charge of the panel, the readout's own click is left to it.
    @objc private func readoutClicked() {
        guard !menuBarOpensPanel else { return }
        toggle(takingKeyboard: true, askedBy: "a click on the readout")
    }

    private func toggle(takingKeyboard: Bool, askedBy: String) {
        guard let button = statusItem?.button, let panel else { return }
        panel.toggle(below: button, takingKeyboard: takingKeyboard, askedBy: askedBy)
        guard !menuBarOpensPanel else { return }
        let open = panel.isOpen
        DispatchQueue.main.async {
            button.highlight(open)
        }
    }

    private func panelClosed() {
        if !menuBarOpensPanel {
            statusItem?.button?.highlight(false)
        }
        if #available(macOS 27.0, *) {
            statusItem?.expandedInterfaceSession?.cancel()
        }
    }

    // MARK: Drawing the readout

    @objc private func surroundingsChanged() {
        room.surroundingsChanged()
        refreshReadout()
    }

    private func refreshReadout() {
        guard let button = statusItem?.button else { return }
        let choice = readout.choice
        let form = ReadoutFit.form(for: choice, room: roomBesideCutOut(for: button)) { Double(MenuBarReadout.width(of: $0)) }
        if readout.showing != form {
            readout.showing = form
            let roomSaid = allowedWidth.map { "room for \(Int($0)) points beside the camera cut-out" } ?? "no limit on room"
            let leftEdge = button.window.map { "\(Int($0.frame.minX))" } ?? "unknown"
            Self.log.notice("Menu bar shows \(form.parts.map(\.name).joined(separator: ", "), privacy: .public)\(form.showsNumbers ? " with numbers" : "", privacy: .public); \(ReadoutFit.note(for: choice, showing: form) ?? "the whole choice fits", privacy: .public); \(roomSaid, privacy: .public); left edge was at \(leftEdge, privacy: .public)")
        }

        let drawing = MenuBarReadout.Drawing(
            items: ReadoutContent.items(for: form, rows: model.rows),
            strainElsewhere: ReadoutContent.strainElsewhere(than: form, rows: model.rows),
            onDarkMenuBar: button.effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        )
        guard drawing != drawn else { return }
        drawn = drawing

        let widthBefore = button.image?.size.width
        button.image = MenuBarReadout.image(for: drawing)
        let readings = ReadoutContent.words(for: choice, rows: model.rows)
        let words = (model.strains.map(\.headline) + [readings]).filter { !$0.isEmpty }.joined(separator: ". ")
        button.toolTip = words
        button.setAccessibilityLabel(words.isEmpty ? "Machine Data" : "Machine Data. \(words)")
        if button.image?.size.width != widthBefore {
            lookAgainSoon()
        }
    }

    /// How wide the readout may be without sliding behind the camera cut-out, or nil when there is no limit.
    private func roomBesideCutOut(for button: NSStatusBarButton) -> Double? {
        let window = button.window
        let clearArea = (window?.screen ?? NSScreen.main)?.auxiliaryTopRightArea
        let cutOutEnd = clearArea.flatMap { $0.isEmpty ? nil : Double($0.minX) }

        var position: ReadoutRoom.Position?
        if let frame = window?.frame, frame.height > 0, let showing = button.image?.size.width {
            let padding = Double(frame.width - showing)
            guard Self.believablePadding.contains(padding) else { return allowedWidth }
            position = ReadoutRoom.Position(leftEdge: frame.minX, rightEdge: frame.maxX, padding: padding, widthShowing: showing)
        }
        allowedWidth = room.width(for: position, cutOutEnd: cutOutEnd)
        return allowedWidth
    }

    private func lookAgainSoon() {
        guard !secondLookPending else { return }
        secondLookPending = true
        DispatchQueue.main.asyncAfter(deadline: .now() + Self.secondLookDelay) { [weak self] in
            self?.secondLookPending = false
            self?.refreshReadout()
        }
    }
}
