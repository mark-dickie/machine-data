import AppKit

/// From macOS 27 the menu bar itself says when a readout's panel should show and when it should close.
/// Following it lets the readout take part in moving along the menu bar by keyboard, or with the button held down.
@available(macOS 27.0, *)
final class PanelSignals: NSObject, NSStatusItemExpandedInterfaceDelegate {
    private let show: @MainActor () -> Void
    private let close: @MainActor () -> Void

    init(show: @escaping @MainActor () -> Void, close: @escaping @MainActor () -> Void) {
        self.show = show
        self.close = close
    }

    func statusItem(_ statusItem: NSStatusItem, didBegin session: NSStatusItemExpandedInterfaceSession) {
        let show = show
        MainActor.assumeIsolated { show() }
    }

    func statusItemDidEndExpandedInterfaceSession(_ statusItem: NSStatusItem, animated: Bool) {
        let close = close
        MainActor.assumeIsolated { close() }
    }
}
