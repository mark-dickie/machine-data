import Observation
import ServiceManagement

/// Whether macOS opens Machine Data at login.
@MainActor
@Observable
final class LoginSetting {
    private(set) var isOn: Bool
    private(set) var problem: String?

    init() {
        isOn = SMAppService.mainApp.status == .enabled
    }

    /// A switch position that is shown and not read from macOS, for drawing a picture of the app.
    init(isOn: Bool) {
        self.isOn = isOn
    }

    func set(_ on: Bool) {
        do {
            if on {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
            problem = SMAppService.mainApp.status == .requiresApproval
                ? "macOS wants your say-so first. Open System Settings, choose General, then Login Items, and allow Machine Data."
                : nil
        } catch {
            problem = "macOS would not change this. Check that Machine Data is in the Applications folder, then try again."
        }
        isOn = SMAppService.mainApp.status == .enabled
    }
}
