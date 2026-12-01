import AppKit
import OSLog
import SwiftUI

/// The panel that drops down from the menu bar. It never takes the place of the app in front.
final class PanelWindow: NSPanel {
    var onEscape: (() -> Void)?

    init(content: NSView) {
        super.init(
            contentRect: NSRect(x: 0, y: 0, width: Theme.panelWidth, height: 600),
            styleMask: [.borderless, .nonactivatingPanel, .fullSizeContentView],
            backing: .buffered,
            defer: true
        )
        isFloatingPanel = true
        level = .popUpMenu
        collectionBehavior = [.transient, .ignoresCycle, .fullScreenAuxiliary]
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        hidesOnDeactivate = false
        isMovable = false
        isReleasedWhenClosed = false
        animationBehavior = .utilityWindow

        let glass = NSVisualEffectView()
        glass.material = .popover
        glass.blendingMode = .behindWindow
        glass.state = .active
        glass.maskImage = Self.roundedMask(radius: Theme.panelRadius)
        content.translatesAutoresizingMaskIntoConstraints = false
        glass.addSubview(content)
        NSLayoutConstraint.activate([
            content.leadingAnchor.constraint(equalTo: glass.leadingAnchor),
            content.trailingAnchor.constraint(equalTo: glass.trailingAnchor),
            content.topAnchor.constraint(equalTo: glass.topAnchor),
            content.bottomAnchor.constraint(equalTo: glass.bottomAnchor),
        ])
        contentView = glass
    }

    override var canBecomeKey: Bool { true }

    override func cancelOperation(_ sender: Any?) {
        onEscape?()
    }

    private static func roundedMask(radius: CGFloat) -> NSImage {
        let side = radius * 2 + 1
        let mask = NSImage(size: NSSize(width: side, height: side), flipped: false) { rect in
            NSColor.black.setFill()
            NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius).fill()
            return true
        }
        mask.capInsets = NSEdgeInsets(top: radius, left: radius, bottom: radius, right: radius)
        mask.resizingMode = .stretch
        return mask
    }
}

/// The panel's content, free to scroll on a screen too short to show it all.
struct PanelRoot: View {
    let model: MachineModel
    let login: LoginSetting
    let readout: ReadoutSettings
    let quit: () -> Void
    let heightChanged: (CGFloat) -> Void

    var body: some View {
        ScrollView(.vertical) {
            PanelView(model: model, login: login, readout: readout, quit: quit)
                .onGeometryChange(for: CGFloat.self) { proxy in
                    proxy.size.height
                } action: { height in
                    heightChanged(height)
                }
        }
        .scrollBounceBehavior(.basedOnSize)
    }
}

/// Opens the panel under the menu bar readout and closes it on a click elsewhere, on Escape, or on a change of desktop.
@MainActor
final class PanelController: NSObject {
    private static let gapBelowMenuBar: CGFloat = 5
    private static let screenMargin: CGFloat = 8
    private static let log = Logger(subsystem: "com.cayman.machinedata", category: "panel")

    private let model: MachineModel
    private let isOverReadout: (NSPoint) -> Bool
    private let onClose: () -> Void
    private var window: PanelWindow?
    private var clickWatcher: Any?
    private var anchor = NSRect.zero
    private var screen: NSScreen?
    private var contentHeight: CGFloat = 600

    init(
        model: MachineModel,
        login: LoginSetting,
        readout: ReadoutSettings,
        quit: @escaping () -> Void,
        isOverReadout: @escaping (NSPoint) -> Bool,
        onClose: @escaping () -> Void
    ) {
        self.model = model
        self.isOverReadout = isOverReadout
        self.onClose = onClose
        super.init()

        let root = PanelRoot(model: model, login: login, readout: readout, quit: quit) { [weak self] height in
            self?.contentHeight = height
            self?.place()
        }
        let window = PanelWindow(content: NSHostingView(rootView: root))
        window.onEscape = { [weak self] in self?.close(askedBy: "the Escape key") }
        self.window = window

        NSWorkspace.shared.notificationCenter.addObserver(
            self, selector: #selector(desktopChanged), name: NSWorkspace.activeSpaceDidChangeNotification, object: nil
        )
    }

    var isOpen: Bool { window?.isVisible ?? false }

    func toggle(below button: NSStatusBarButton, takingKeyboard: Bool, askedBy: String) {
        if isOpen {
            close(askedBy: askedBy)
        } else {
            open(below: button, takingKeyboard: takingKeyboard, askedBy: askedBy)
        }
    }

    /// A click on the readout takes the keyboard, so Escape closes the panel.
    /// Opening the app a second time shows the panel without taking the keyboard from the app in use.
    func open(below button: NSStatusBarButton, takingKeyboard: Bool, askedBy: String) {
        guard !isOpen, let window, let spot = Self.spot(below: button, clicked: takingKeyboard) else { return }
        anchor = spot.anchor
        screen = spot.screen
        model.panelIsOpen = true
        place()
        window.orderFrontRegardless()
        if takingKeyboard {
            window.makeKey()
        }
        clickWatcher = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown, .otherMouseDown]) { [weak self] _ in
            self?.clickedOutsideThePanel()
        }
        Self.log.notice("Panel opened by \(askedBy, privacy: .public) at \(NSStringFromRect(window.frame), privacy: .public)")
    }

    func close(askedBy: String) {
        guard isOpen else { return }
        if let clickWatcher {
            NSEvent.removeMonitor(clickWatcher)
        }
        clickWatcher = nil
        window?.orderOut(nil)
        model.panelIsOpen = false
        Self.log.notice("Panel closed by \(askedBy, privacy: .public)")
        onClose()
    }

    /// The menu bar is drawn by macOS, so a click on the readout arrives here as a click outside the app.
    /// It is left alone: the readout's own handling opens or closes the panel, and closing here as well would open it again.
    private func clickedOutsideThePanel() {
        guard !isOverReadout(NSEvent.mouseLocation) else { return }
        close(askedBy: "a click elsewhere")
    }

    @objc private func desktopChanged() {
        close(askedBy: "a change of desktop")
    }

    /// Where the panel hangs from: the readout itself when macOS says where that is,
    /// otherwise the pointer that clicked it, otherwise the right-hand end of the menu bar.
    private static func spot(below button: NSStatusBarButton, clicked: Bool) -> (anchor: NSRect, screen: NSScreen)? {
        if let buttonWindow = button.window, buttonWindow.frame.width > 0 {
            let readout = buttonWindow.convertToScreen(button.convert(button.bounds, to: nil))
            if let screen = buttonWindow.screen ?? NSScreen.screens.first(where: { $0.frame.intersects(readout) }) {
                return (readout, screen)
            }
        }
        let pointer = NSEvent.mouseLocation
        guard let screen = NSScreen.screens.first(where: { $0.frame.contains(pointer) }) ?? NSScreen.main else { return nil }
        let menuBarBottom = screen.visibleFrame.maxY
        let middle = clicked ? pointer.x : screen.visibleFrame.maxX - Theme.panelWidth / 2
        return (NSRect(x: middle, y: menuBarBottom, width: 0, height: screen.frame.maxY - menuBarBottom), screen)
    }

    /// Keeps the panel's top edge under the menu bar however tall its content grows.
    private func place() {
        guard let window, let visible = screen?.visibleFrame else { return }
        let height = min(contentHeight, visible.height - Self.screenMargin * 2)
        let left = min(max(anchor.midX - Theme.panelWidth / 2, visible.minX + Self.screenMargin), visible.maxX - Theme.panelWidth - Self.screenMargin)
        let top = min(anchor.minY, visible.maxY) - Self.gapBelowMenuBar
        window.setFrame(NSRect(x: left, y: top - height, width: Theme.panelWidth, height: height), display: true)
    }
}
