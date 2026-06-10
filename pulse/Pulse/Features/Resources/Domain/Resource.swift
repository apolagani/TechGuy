import Foundation

enum ResourceKind: String, Codable, CaseIterable, Identifiable, Sendable {
    case document, video, link, template

    var id: String { rawValue }
    var label: String { rawValue.capitalized }
    var symbol: String {
        switch self {
        case .document: return "doc.text.fill"
        case .video: return "play.rectangle.fill"
        case .link: return "link"
        case .template: return "square.on.square.dashed"
        }
    }
}

enum ResourceCategory: String, Codable, CaseIterable, Identifiable, Sendable {
    case competitiveEvents, officerToolkit, brandAssets, programsOfWork, faq

    var id: String { rawValue }
    var label: String {
        switch self {
        case .competitiveEvents: return "Competitive Events"
        case .officerToolkit: return "Officer Toolkit"
        case .brandAssets: return "Brand Assets"
        case .programsOfWork: return "Programs of Work"
        case .faq: return "FAQ"
        }
    }
}

struct FBLAResource: Identifiable, Hashable, Codable, Sendable {
    let id: String
    var title: String
    var summary: String
    var kind: ResourceKind
    var category: ResourceCategory
    var url: URL
    var tags: [String]
}

protocol ResourceRepository: Sendable {
    func resources() async throws -> [FBLAResource]
}
