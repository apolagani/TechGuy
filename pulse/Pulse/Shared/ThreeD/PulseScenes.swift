import SwiftUI
import SceneKit

/// Builders for Pulse's three SceneKit scenes (PRD §11). Each consumer pairs
/// these with a 2D fallback for Reduce Motion / reduce-effects mode.
enum PulseScenes {

    private static let fblaBlueUI = UIColor(red: 0.149, green: 0.518, blue: 0.824, alpha: 1)
    private static let goldUI = UIColor(red: 1.0, green: 0.78, blue: 0.17, alpha: 1)
    private static let cyanUI = UIColor(red: 0.133, green: 0.827, blue: 0.933, alpha: 1)
    private static let magentaUI = UIColor(red: 0.91, green: 0.475, blue: 0.976, alpha: 1)

    // MARK: Onboarding diamond (PRD §11.1)

    static func diamondScene(spin: Bool) -> SCNScene {
        let scene = SCNScene()
        scene.background.contents = UIColor.clear

        let diamond = SCNNode(geometry: GeometryFactory.gem())
        diamond.geometry?.materials = [Materials.gem(fblaBlueUI)]
        diamond.scale = SCNVector3(1.15, 1.15, 1.15)
        diamond.position = SCNVector3(0, 0.25, 0)
        if spin {
            diamond.runAction(.repeatForever(.rotateBy(x: 0, y: 2 * .pi, z: 0, duration: 14)))
        }
        scene.rootNode.addChildNode(diamond)

        // Gold girdle accent ring.
        let ring = SCNNode(geometry: SCNTorus(ringRadius: 1.18, pipeRadius: 0.012))
        ring.geometry?.materials = [Materials.glow(goldUI, alpha: 0.6)]
        ring.position = diamond.position
        if spin {
            ring.runAction(.repeatForever(.rotateBy(x: 0, y: -2 * .pi, z: 0, duration: 22)))
        }
        scene.rootNode.addChildNode(ring)

        // Drifting shimmer particles.
        let particles = SCNParticleSystem()
        particles.birthRate = 16
        particles.particleLifeSpan = 6
        particles.particleSize = 0.045
        particles.particleSizeVariation = 0.03
        particles.emitterShape = SCNSphere(radius: 2.6)
        particles.particleVelocity = 0.06
        particles.particleVelocityVariation = 0.05
        particles.particleImage = Materials.particleSprite(color: cyanUI)
        particles.blendMode = .additive
        particles.particleColor = cyanUI
        let emitter = SCNNode()
        emitter.addParticleSystem(particles)
        scene.rootNode.addChildNode(emitter)

        addStandardLights(to: scene)
        addCamera(to: scene, position: SCNVector3(0, 0.4, 5.4), bloom: 0.9)
        return scene
    }

    /// Tap-to-continue "break apart": burst + fade, ~0.8s (PRD §11.1).
    static func detonateDiamond(in scene: SCNScene) {
        guard let diamond = scene.rootNode.childNodes.first(where: { $0.geometry is SCNGeometry && !($0.geometry is SCNTorus) }) else { return }
        let burst = SCNParticleSystem()
        burst.birthRate = 500
        burst.emissionDuration = 0.18
        burst.particleLifeSpan = 0.9
        burst.particleSize = 0.06
        burst.particleVelocity = 2.4
        burst.particleVelocityVariation = 1.2
        burst.particleImage = Materials.particleSprite(color: goldUI)
        burst.blendMode = .additive
        burst.loops = false
        diamond.addParticleSystem(burst)
        diamond.runAction(.group([
            .scale(to: 1.6, duration: 0.25),
            .fadeOut(duration: 0.5),
        ]))
    }

    // MARK: Trophy cabinet (PRD §11.2)

    static func cabinetScene(earned: [Achievement]) -> SCNScene {
        let scene = SCNScene()
        scene.background.contents = UIColor.clear

        let shelf = SCNNode()
        shelf.name = "shelf"
        let count = earned.count
        for (index, achievement) in earned.enumerated() {
            let medallion = medallionNode(for: achievement.kind)
            let x = (Float(index) - Float(count - 1) / 2) * 1.45
            medallion.position = SCNVector3(x, 0, 0)
            // Phase-offset idle motion so the shelf feels alive, not metronomic.
            let phase = Double(index) * 0.4
            medallion.runAction(.repeatForever(.rotateBy(x: 0, y: 2 * .pi, z: 0, duration: 9 + phase)))
            let bob = SCNAction.sequence([
                .moveBy(x: 0, y: 0.16, z: 0, duration: 1.6 + phase * 0.2),
                .moveBy(x: 0, y: -0.16, z: 0, duration: 1.6 + phase * 0.2),
            ])
            bob.timingMode = .easeInEaseOut
            medallion.runAction(.repeatForever(bob))
            shelf.addChildNode(medallion)
        }
        scene.rootNode.addChildNode(shelf)

        addStandardLights(to: scene)
        let width = max(Float(count) * 1.45, 3)
        addCamera(to: scene, position: SCNVector3(0, 0.4, width * 0.85 + 2.2), bloom: 0.6)
        return scene
    }

    /// Shape encodes category; a gold Pulse ring frames every medallion
    /// (PRD §12: the mark frames achievements).
    private static func medallionNode(for kind: AchievementKind) -> SCNNode {
        let geometry: SCNGeometry
        let color: UIColor
        switch kind.shape {
        case .icosahedron:
            geometry = GeometryFactory.icosahedron()
            color = goldUI
        case .octahedron:
            geometry = GeometryFactory.octahedron()
            color = cyanUI
        case .tetrahedron:
            geometry = GeometryFactory.tetrahedron()
            color = magentaUI
        case .torus:
            geometry = SCNTorus(ringRadius: 0.42, pipeRadius: 0.16)
            color = fblaBlueUI
        }
        geometry.materials = [Materials.gem(color)]
        let node = SCNNode(geometry: geometry)
        node.scale = SCNVector3(0.55, 0.55, 0.55)
        node.name = "ach|\(kind.rawValue)"

        let frame = SCNNode(geometry: SCNTorus(ringRadius: 1.05, pipeRadius: 0.02))
        frame.geometry?.materials = [Materials.glow(goldUI, alpha: 0.5)]
        frame.eulerAngles.x = .pi / 2
        node.addChildNode(frame)
        return node
    }

    // MARK: Networking radar (PRD §11.3)

    static func radarScene() -> SCNScene {
        let scene = SCNScene()
        scene.background.contents = UIColor.clear

        for radius in [1.5, 3.0, 4.5] {
            let ring = SCNNode(geometry: SCNTorus(ringRadius: CGFloat(radius), pipeRadius: 0.014))
            ring.geometry?.materials = [Materials.glow(cyanUI, alpha: radius == 4.5 ? 0.25 : 0.4)]
            scene.rootNode.addChildNode(ring)
        }

        let center = SCNNode(geometry: SCNSphere(radius: 0.3))
        center.geometry?.materials = [Materials.gem(goldUI, emission: 0.5)]
        center.name = "center"
        let halo = SCNNode(geometry: SCNTorus(ringRadius: 0.46, pipeRadius: 0.02))
        halo.geometry?.materials = [Materials.glow(goldUI)]
        center.addChildNode(halo)
        scene.rootNode.addChildNode(center)

        let sweep = SCNNode(geometry: SCNTorus(ringRadius: 0.8, pipeRadius: 0.01))
        sweep.name = "sweep"
        sweep.geometry?.materials = [Materials.glow(cyanUI, alpha: 0.8)]
        let grow = SCNAction.sequence([
            .scale(to: 5.6, duration: 2.6),
            .scale(to: 0.2, duration: 0),
        ])
        sweep.runAction(.repeatForever(grow))
        sweep.opacity = 0.5
        scene.rootNode.addChildNode(sweep)

        let container = SCNNode()
        container.name = "members"
        scene.rootNode.addChildNode(container)

        addStandardLights(to: scene)
        addCamera(to: scene, position: SCNVector3(0, 8.4, 6.2), bloom: 0.7, lookAtOrigin: true)
        return scene
    }

    /// Diffs the member container against a snapshot; positions animate via
    /// SCNTransaction so orbs glide between updates.
    static func updateRadar(scene: SCNScene, members: [NearbyMember]) {
        guard let container = scene.rootNode.childNode(withName: "members", recursively: false) else { return }
        var seen = Set<String>()

        SCNTransaction.begin()
        SCNTransaction.animationDuration = 0.9
        SCNTransaction.animationTimingFunction = CAMediaTimingFunction(name: .easeInEaseOut)

        for nearby in members {
            let nodeName = "m|\(nearby.member.id)"
            seen.insert(nodeName)
            let radius = Float(1.2 + min(nearby.distanceMeters, 50) / 50 * 3.3)
            let position = SCNVector3(
                cos(Float(nearby.bearing)) * radius,
                0,
                sin(Float(nearby.bearing)) * radius
            )
            if let existing = container.childNode(withName: nodeName, recursively: false) {
                existing.position = position
            } else {
                let orb = SCNNode(geometry: SCNSphere(radius: 0.17))
                orb.geometry?.materials = [
                    Materials.gem(nearby.isConnection ? goldUI : fblaBlueUI, emission: 0.45)
                ]
                orb.name = nodeName
                if nearby.isConnection {
                    let ring = SCNNode(geometry: SCNTorus(ringRadius: 0.27, pipeRadius: 0.015))
                    ring.geometry?.materials = [Materials.glow(goldUI, alpha: 0.7)]
                    orb.addChildNode(ring)
                }
                orb.position = position
                container.addChildNode(orb)
            }
        }
        for child in container.childNodes where !(child.name.map(seen.contains) ?? true) {
            child.removeFromParentNode()
        }
        SCNTransaction.commit()
    }

    // MARK: Shared rig

    private static func addStandardLights(to scene: SCNScene) {
        let ambient = SCNNode()
        ambient.light = SCNLight()
        ambient.light?.type = .ambient
        ambient.light?.intensity = 350
        ambient.light?.color = UIColor(white: 0.85, alpha: 1)
        scene.rootNode.addChildNode(ambient)

        let key = SCNNode()
        key.light = SCNLight()
        key.light?.type = .omni
        key.light?.intensity = 900
        key.position = SCNVector3(4, 6, 6)
        scene.rootNode.addChildNode(key)

        let rim = SCNNode()
        rim.light = SCNLight()
        rim.light?.type = .omni
        rim.light?.intensity = 500
        rim.light?.color = cyanUI
        rim.position = SCNVector3(-5, -2, -4)
        scene.rootNode.addChildNode(rim)
    }

    private static func addCamera(
        to scene: SCNScene,
        position: SCNVector3,
        bloom: CGFloat,
        lookAtOrigin: Bool = false
    ) {
        let camera = SCNCamera()
        camera.wantsHDR = true
        camera.bloomIntensity = bloom
        camera.bloomThreshold = 0.55
        let node = SCNNode()
        node.camera = camera
        node.position = position
        if lookAtOrigin {
            let target = SCNNode()
            scene.rootNode.addChildNode(target)
            node.constraints = [SCNLookAtConstraint(target: target)]
        }
        scene.rootNode.addChildNode(node)
    }
}
