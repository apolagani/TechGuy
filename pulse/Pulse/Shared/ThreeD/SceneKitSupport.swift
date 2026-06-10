import SwiftUI
import SceneKit

/// Procedural flat-shaded geometry. Every 3D asset in Pulse is generated in
/// code — zero .scn/.glb files in the bundle, nothing to license, nothing to
/// bloat the build (PRD §11 caps assets at 500KB; ours total 0).
enum GeometryFactory {

    /// Builds flat-shaded geometry from triangle faces by duplicating
    /// vertices per face with face normals — gives gems and medallions their
    /// crisp, cut-stone look (smooth normals would read as blobs).
    static func flatShaded(vertices: [SCNVector3], faces: [[Int]]) -> SCNGeometry {
        var outVertices: [SCNVector3] = []
        var outNormals: [SCNVector3] = []
        var indices: [Int32] = []

        for face in faces {
            guard face.count == 3 else { continue }
            let a = vertices[face[0]], b = vertices[face[1]], c = vertices[face[2]]
            let normal = faceNormal(a, b, c)
            for v in [a, b, c] {
                indices.append(Int32(outVertices.count))
                outVertices.append(v)
                outNormals.append(normal)
            }
        }

        let vertexSource = SCNGeometrySource(vertices: outVertices)
        let normalSource = SCNGeometrySource(normals: outNormals)
        let element = SCNGeometryElement(indices: indices, primitiveType: .triangles)
        return SCNGeometry(sources: [vertexSource, normalSource], elements: [element])
    }

    private static func faceNormal(_ a: SCNVector3, _ b: SCNVector3, _ c: SCNVector3) -> SCNVector3 {
        let u = SCNVector3(b.x - a.x, b.y - a.y, b.z - a.z)
        let v = SCNVector3(c.x - a.x, c.y - a.y, c.z - a.z)
        var n = SCNVector3(
            u.y * v.z - u.z * v.y,
            u.z * v.x - u.x * v.z,
            u.x * v.y - u.y * v.x
        )
        let length = max(sqrt(n.x * n.x + n.y * n.y + n.z * n.z), 0.0001)
        n.x /= length; n.y /= length; n.z /= length
        return n
    }

    // MARK: Polyhedra tables

    static func icosahedron() -> SCNGeometry {
        let phi = Float((1 + sqrt(5.0)) / 2)
        let raw: [SCNVector3] = [
            SCNVector3(-1, phi, 0), SCNVector3(1, phi, 0), SCNVector3(-1, -phi, 0), SCNVector3(1, -phi, 0),
            SCNVector3(0, -1, phi), SCNVector3(0, 1, phi), SCNVector3(0, -1, -phi), SCNVector3(0, 1, -phi),
            SCNVector3(phi, 0, -1), SCNVector3(phi, 0, 1), SCNVector3(-phi, 0, -1), SCNVector3(-phi, 0, 1),
        ].map(normalized)
        let faces: [[Int]] = [
            [0, 11, 5], [0, 5, 1], [0, 1, 7], [0, 7, 10], [0, 10, 11],
            [1, 5, 9], [5, 11, 4], [11, 10, 2], [10, 7, 6], [7, 1, 8],
            [3, 9, 4], [3, 4, 2], [3, 2, 6], [3, 6, 8], [3, 8, 9],
            [4, 9, 5], [2, 4, 11], [6, 2, 10], [8, 6, 7], [9, 8, 1],
        ]
        return flatShaded(vertices: raw, faces: faces)
    }

    static func octahedron() -> SCNGeometry {
        let v: [SCNVector3] = [
            SCNVector3(1, 0, 0), SCNVector3(-1, 0, 0), SCNVector3(0, 1, 0),
            SCNVector3(0, -1, 0), SCNVector3(0, 0, 1), SCNVector3(0, 0, -1),
        ]
        let faces: [[Int]] = [
            [2, 4, 0], [2, 0, 5], [2, 5, 1], [2, 1, 4],
            [3, 0, 4], [3, 5, 0], [3, 1, 5], [3, 4, 1],
        ]
        return flatShaded(vertices: v, faces: faces)
    }

    static func tetrahedron() -> SCNGeometry {
        let s = Float(1.0 / sqrt(3.0))
        let v: [SCNVector3] = [
            SCNVector3(s, s, s), SCNVector3(s, -s, -s), SCNVector3(-s, s, -s), SCNVector3(-s, -s, s),
        ]
        let faces: [[Int]] = [[0, 1, 2], [0, 3, 1], [0, 2, 3], [1, 3, 2]]
        return flatShaded(vertices: v, faces: faces)
    }

    /// Brilliant-cut gem: octagonal girdle, raised table, deep pavilion —
    /// the 3D realization of the FBLA diamond in the Pulse mark.
    static func gem() -> SCNGeometry {
        var vertices: [SCNVector3] = []
        for i in 0..<8 {       // girdle ring (indices 0–7)
            let angle = Float(i) * .pi / 4
            vertices.append(SCNVector3(cos(angle), 0, sin(angle)))
        }
        for i in 0..<8 {       // table ring (indices 8–15)
            let angle = (Float(i) + 0.5) * .pi / 4
            vertices.append(SCNVector3(cos(angle) * 0.58, 0.42, sin(angle) * 0.58))
        }
        vertices.append(SCNVector3(0, 0.5, 0))     // 16: table center
        vertices.append(SCNVector3(0, -1.25, 0))   // 17: pavilion apex

        var faces: [[Int]] = []
        for i in 0..<8 {
            let g0 = i, g1 = (i + 1) % 8
            let t0 = 8 + i, t1 = 8 + (i + 1) % 8
            faces.append([g0, g1, t0])      // crown facet
            faces.append([t0, g1, t1])      // crown facet
            faces.append([16, t0, t1])      // table fan
            faces.append([17, g1, g0])      // pavilion facet
        }
        return flatShaded(vertices: vertices, faces: faces)
    }

    private static func normalized(_ v: SCNVector3) -> SCNVector3 {
        let length = max(sqrt(v.x * v.x + v.y * v.y + v.z * v.z), 0.0001)
        return SCNVector3(v.x / length, v.y / length, v.z / length)
    }
}

enum Materials {
    /// PRD §11.1 PBR spec: metalness 0.6, roughness 0.2.
    static func gem(_ color: UIColor, emission: CGFloat = 0.18) -> SCNMaterial {
        let m = SCNMaterial()
        m.lightingModel = .physicallyBased
        m.diffuse.contents = color
        m.metalness.contents = 0.6
        m.roughness.contents = 0.2
        m.emission.contents = color.withAlphaComponent(emission)
        m.isDoubleSided = true
        return m
    }

    static func glow(_ color: UIColor, alpha: CGFloat = 0.85) -> SCNMaterial {
        let m = SCNMaterial()
        m.lightingModel = .constant
        m.diffuse.contents = color.withAlphaComponent(alpha)
        m.emission.contents = color
        m.isDoubleSided = true
        return m
    }

    /// Soft round sprite for particle systems, drawn at runtime.
    static func particleSprite(color: UIColor) -> UIImage {
        let size = CGSize(width: 32, height: 32)
        return UIGraphicsImageRenderer(size: size).image { ctx in
            let colors = [color.withAlphaComponent(0.9).cgColor, color.withAlphaComponent(0).cgColor]
            guard let gradient = CGGradient(
                colorsSpace: CGColorSpaceCreateDeviceRGB(),
                colors: colors as CFArray,
                locations: [0, 1]
            ) else { return }
            ctx.cgContext.drawRadialGradient(
                gradient,
                startCenter: CGPoint(x: 16, y: 16), startRadius: 0,
                endCenter: CGPoint(x: 16, y: 16), endRadius: 16,
                options: []
            )
        }
    }
}

/// SCNView wrapper with named-node tap handling. `allowsCameraControl` gives
/// drag-to-orbit and pinch-to-zoom for free (trophy cabinet, radar).
struct SceneKitView: UIViewRepresentable {
    var scene: SCNScene
    var allowsCameraControl = false
    var onTapNode: ((String) -> Void)? = nil

    func makeUIView(context: Context) -> SCNView {
        let view = SCNView()
        view.scene = scene
        view.backgroundColor = .clear
        view.antialiasingMode = .multisampling4X
        view.allowsCameraControl = allowsCameraControl
        view.preferredFramesPerSecond = 60
        if onTapNode != nil {
            let tap = UITapGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.tapped(_:)))
            view.addGestureRecognizer(tap)
        }
        return view
    }

    func updateUIView(_ view: SCNView, context: Context) {
        if view.scene !== scene {
            view.scene = scene
        }
        context.coordinator.onTapNode = onTapNode
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(onTapNode: onTapNode)
    }

    final class Coordinator: NSObject {
        var onTapNode: ((String) -> Void)?

        init(onTapNode: ((String) -> Void)?) {
            self.onTapNode = onTapNode
        }

        @objc func tapped(_ gesture: UITapGestureRecognizer) {
            guard let view = gesture.view as? SCNView, let onTapNode else { return }
            let point = gesture.location(in: view)
            let hits = view.hitTest(point, options: [.searchMode: SCNHitTestSearchMode.all.rawValue])
            // Walk up the hierarchy: taps land on child geometry of named nodes.
            for hit in hits {
                var node: SCNNode? = hit.node
                while let current = node {
                    if let name = current.name, !name.isEmpty {
                        onTapNode(name)
                        return
                    }
                    node = current.parent
                }
            }
        }
    }
}
