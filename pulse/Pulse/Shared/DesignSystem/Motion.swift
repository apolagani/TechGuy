import SwiftUI
import UIKit
import CoreMotion

/// Motion tokens. The PRD specifies physics constants (damping/mass/stiffness);
/// SwiftUI springs take response/dampingFraction, so each token below is the
/// closed-form conversion of the PRD values:
///   response = 2π·√(m/k),  dampingFraction = c / (2·√(k·m))
extension DS {
    enum Spring {
        /// PRD `spring` — damping 18, mass 1, stiffness 220.
        static let standard = Animation.spring(response: 0.42, dampingFraction: 0.61)
        /// PRD `softSpring` — damping 24, mass 1, stiffness 140.
        static let soft = Animation.spring(response: 0.53, dampingFraction: 1.0)
        /// PRD `snappy` — damping 14, mass 0.8, stiffness 320.
        static let snappy = Animation.spring(response: 0.31, dampingFraction: 0.44)
    }
}

/// Device-tilt source that drives the specular highlight on glass surfaces.
/// One shared instance: CoreMotion updates are battery-relevant, so consumers
/// register/unregister and updates stop when nobody is listening, when Low
/// Power Mode is on, or when the user has Reduce Motion enabled.
@Observable
final class MotionTilt {
    static let shared = MotionTilt()

    /// Smoothed attitude offsets, roughly -1...1.
    private(set) var x: Double = 0
    private(set) var y: Double = 0

    private let manager = CMMotionManager()
    private var listeners = 0

    private init() {}

    var isAvailable: Bool {
        manager.isDeviceMotionAvailable
            && !ProcessInfo.processInfo.isLowPowerModeEnabled
            && !UIAccessibility.isReduceMotionEnabled
    }

    func attach() {
        listeners += 1
        guard listeners == 1, isAvailable else { return }
        manager.deviceMotionUpdateInterval = 1.0 / 30.0
        manager.startDeviceMotionUpdates(to: .main) { [weak self] motion, _ in
            guard let self, let attitude = motion?.attitude else { return }
            // Low-pass filter so the highlight glides instead of jittering.
            let targetX = max(-1, min(1, attitude.roll / (.pi / 4)))
            let targetY = max(-1, min(1, attitude.pitch / (.pi / 4)))
            self.x += (targetX - self.x) * 0.15
            self.y += (targetY - self.y) * 0.15
        }
    }

    func detach() {
        listeners = max(0, listeners - 1)
        if listeners == 0 {
            manager.stopDeviceMotionUpdates()
            x = 0
            y = 0
        }
    }
}
