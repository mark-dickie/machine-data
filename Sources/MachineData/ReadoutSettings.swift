import Foundation
import MachineDataCore
import Observation

/// What has been chosen to show in the menu bar, kept between launches.
@MainActor
@Observable
final class ReadoutSettings {
    private static let partsKey = "menuBarParts"
    private static let numbersKey = "menuBarNumbersUnderNames"
    /// An earlier build kept the numbers setting under this name and saved "off" by itself whenever a part was ticked,
    /// so what it holds was never chosen. It is cleared, and numbers show until they are switched off by hand.
    private static let supersededNumbersKey = "menuBarShowsNumbers"

    private(set) var choice: ReadoutChoice
    /// What is drawn right now. It is less than the choice when the menu bar is short of room.
    var showing: ReadoutForm?

    @ObservationIgnored var onChange: (() -> Void)?
    @ObservationIgnored private let store: UserDefaults?

    init(store: UserDefaults = .standard) {
        self.store = store
        store.removeObject(forKey: Self.supersededNumbersKey)
        choice = ReadoutChoice(storedNames: store.stringArray(forKey: Self.partsKey), showsNumbers: store.object(forKey: Self.numbersKey) as? Bool)
    }

    /// A choice that is used once and not kept, for drawing a picture of the app.
    init(trying choice: ReadoutChoice) {
        store = nil
        self.choice = choice
    }

    var note: String? {
        showing.flatMap { ReadoutFit.note(for: choice, showing: $0) }
    }

    func set(_ part: Part, shown: Bool) {
        var changed = choice
        changed.set(part, shown: shown)
        adopt(changed)
    }

    func setShowsNumbers(_ showsNumbers: Bool) {
        var changed = choice
        changed.showsNumbers = showsNumbers
        adopt(changed)
    }

    private func adopt(_ changed: ReadoutChoice) {
        guard changed != choice else { return }
        choice = changed
        store?.set(changed.storedNames, forKey: Self.partsKey)
        store?.set(changed.showsNumbers, forKey: Self.numbersKey)
        onChange?()
    }
}
