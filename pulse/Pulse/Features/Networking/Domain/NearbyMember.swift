import Foundation

/// One member visible on the Networking Radar.
struct NearbyMember: Identifiable, Hashable, Sendable {
    var member: Member
    var distanceMeters: Double   // ring placement
    var bearing: Double          // radians around the user
    var isConnection: Bool       // draws a link line in the scene

    var id: String { member.id }
}

/// Proximity source contract. Production would back this with CoreBluetooth
/// (BLE advertising at conferences); the demo uses `MockProximityProvider`,
/// which animates seeded members drifting on the rings. Swapping in a real
/// BLE provider touches zero UI code — the dependency points at this
/// protocol only (PRD §6.2, out-of-scope §17).
protocol ProximityProvider: Sendable {
    /// Emits the current set of nearby members, repeatedly, until cancelled.
    func updates() -> AsyncStream<[NearbyMember]>
}
