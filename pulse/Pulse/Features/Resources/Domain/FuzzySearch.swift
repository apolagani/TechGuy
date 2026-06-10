import Foundation

/// Dependency-free fuzzy matcher for the resource library search box.
/// Scoring model (highest wins):
///   • exact substring of title  → 100 minus a small position penalty
///   • all query tokens prefix-match somewhere → 70s
///   • in-order subsequence match → up to 60, penalized per gap
/// Anything below `threshold` is dropped. Unit-tested in FuzzySearchTests.
enum FuzzySearch {
    static let threshold = 28

    static func score(query: String, in candidate: String) -> Int {
        let q = query.lowercased().trimmingCharacters(in: .whitespaces)
        let c = candidate.lowercased()
        guard !q.isEmpty else { return 0 }

        if let range = c.range(of: q) {
            let position = c.distance(from: c.startIndex, to: range.lowerBound)
            return max(60, 100 - min(position, 40))
        }

        // Token prefixes: "comp guide" matches "Competitive event GUIDElines".
        let queryTokens = q.split(separator: " ")
        let candidateTokens = c.split(separator: " ")
        if !queryTokens.isEmpty {
            let matched = queryTokens.allSatisfy { qt in
                candidateTokens.contains { $0.hasPrefix(qt) }
            }
            if matched { return 75 - min(queryTokens.count * 2, 10) }
        }

        // Ordered subsequence with gap penalty.
        var gaps = 0
        var qIndex = q.startIndex
        var lastMatch: Int? = nil
        for (offset, ch) in c.enumerated() {
            guard qIndex < q.endIndex else { break }
            if ch == q[qIndex] {
                if let last = lastMatch, offset - last > 1 {
                    gaps += offset - last - 1
                }
                lastMatch = offset
                qIndex = q.index(after: qIndex)
            }
        }
        guard qIndex == q.endIndex else { return 0 }
        return max(0, 60 - min(gaps * 3, 45))
    }

    /// Ranks resources by best score across title, tags, and summary
    /// (title weighted full, tags 90%, summary 70%).
    static func search(_ query: String, in resources: [FBLAResource]) -> [FBLAResource] {
        guard !query.trimmingCharacters(in: .whitespaces).isEmpty else { return resources }
        return resources
            .map { resource -> (FBLAResource, Int) in
                let title = score(query: query, in: resource.title)
                let tags = resource.tags.map { score(query: query, in: $0) }.max() ?? 0
                let summary = score(query: query, in: resource.summary)
                return (resource, max(title, max(tags * 9 / 10, summary * 7 / 10)))
            }
            .filter { $0.1 >= threshold }
            .sorted { $0.1 > $1.1 }
            .map(\.0)
    }
}
