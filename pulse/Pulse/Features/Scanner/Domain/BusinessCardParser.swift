import Foundation

struct ContactDraft: Hashable, Sendable {
    var name: String?
    var organization: String?
    var title: String?
    var email: String?
    var phone: String?

    var isEmpty: Bool {
        name == nil && organization == nil && email == nil && phone == nil
    }
}

/// Heuristic parser for OCR'd business-card lines (PRD §6.6). Vision hands us
/// unordered text lines; we classify each by shape. Tested in
/// BusinessCardParserTests.
enum BusinessCardParser {
    private static let emailPattern = try! NSRegularExpression(
        pattern: #"[A-Z0-9a-z._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}"#
    )
    private static let phonePattern = try! NSRegularExpression(
        pattern: #"(\+?1[\s.-]?)?(\(?\d{3}\)?[\s.-]?)\d{3}[\s.-]?\d{4}"#
    )
    private static let titleWords = [
        "president", "vice president", "treasurer", "secretary", "advisor", "adviser",
        "director", "manager", "officer", "chair", "coordinator", "ceo", "founder",
    ]
    private static let orgHints = ["fbla", "high school", "academy", "inc", "llc", "company", "chapter", "college"]

    static func parse(lines: [String]) -> ContactDraft {
        var draft = ContactDraft()
        var unclaimed: [String] = []

        for raw in lines {
            let line = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !line.isEmpty else { continue }
            let range = NSRange(line.startIndex..., in: line)

            if draft.email == nil, let m = emailPattern.firstMatch(in: line, range: range),
               let r = Range(m.range, in: line) {
                draft.email = String(line[r]).lowercased()
                continue
            }
            if draft.phone == nil, let m = phonePattern.firstMatch(in: line, range: range),
               let r = Range(m.range, in: line) {
                draft.phone = String(line[r])
                continue
            }
            let lowered = line.lowercased()
            if draft.title == nil, titleWords.contains(where: lowered.contains) {
                draft.title = line
                continue
            }
            if draft.organization == nil, orgHints.contains(where: lowered.contains) {
                draft.organization = line
                continue
            }
            unclaimed.append(line)
        }

        // Name heuristic: shortest unclaimed line of 2–4 capitalized words.
        draft.name = unclaimed
            .filter { line in
                let words = line.split(separator: " ")
                guard (2...4).contains(words.count) else { return false }
                return words.allSatisfy { $0.first?.isUppercase == true }
            }
            .min { $0.count < $1.count }

        if draft.organization == nil {
            draft.organization = unclaimed.first { $0 != draft.name }
        }
        return draft
    }
}
