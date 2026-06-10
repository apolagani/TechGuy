import Foundation
import Observation

/// User preferences, persisted to UserDefaults (none of this is sensitive —
/// secrets live in Keychain, user data in SwiftData).
@MainActor
@Observable
final class AppSettings {
    var hapticsEnabled: Bool {
        didSet {
            UserDefaults.standard.set(hapticsEnabled, forKey: "settings.haptics")
            Haptics.isEnabled = hapticsEnabled
        }
    }

    /// Forces 2D fallbacks for every 3D scene and disables tilt/specular —
    /// for older devices, battery saver demos, and motion-sensitive users
    /// (system Reduce Motion does this automatically; this is the manual switch).
    var reduceEffects: Bool {
        didSet { UserDefaults.standard.set(reduceEffects, forKey: "settings.reduceEffects") }
    }

    var followSystemAppearance: Bool {
        didSet { UserDefaults.standard.set(followSystemAppearance, forKey: "settings.followSystem") }
    }

    /// Developer toggle: deterministic backend failures to demo optimistic
    /// rollback live (every 3rd mutation fails).
    var simulateFailures: Bool {
        didSet {
            UserDefaults.standard.set(simulateFailures, forKey: "settings.simulateFailures")
            let enabled = simulateFailures
            Task { await MockBackend.shared.setSimulateFailures(enabled) }
        }
    }

    init() {
        let defaults = UserDefaults.standard
        hapticsEnabled = defaults.object(forKey: "settings.haptics") as? Bool ?? true
        reduceEffects = defaults.bool(forKey: "settings.reduceEffects")
        followSystemAppearance = defaults.bool(forKey: "settings.followSystem")
        simulateFailures = defaults.bool(forKey: "settings.simulateFailures")
        Haptics.isEnabled = hapticsEnabled
    }
}
