import Foundation

/// One recognized span of speech. Mirrors SFTranscriptionSegment but stays
/// framework-free so the scorer is pure and testable on any platform.
struct TranscriptSegment: Hashable, Codable, Sendable {
    var text: String
    var start: TimeInterval
    var duration: TimeInterval
    var confidence: Double      // 0...1
}

struct PracticeScore: Hashable, Codable, Sendable {
    var wordsPerMinute: Double
    var fillerCount: Int
    var fillerBreakdown: [String: Int]
    var clarity: Double          // mean recognizer confidence, 0...1
    var longestPause: TimeInterval
    var total: Int               // 0...100
    var tips: [String]
}

struct PracticeSession: Identifiable, Hashable, Codable, Sendable {
    let id: String
    var eventName: String
    var date: Date
    var duration: TimeInterval
    var transcript: String
    var score: PracticeScore
}

/// Deterministic rubric-aligned scoring (PRD §6.1: "mock the LLM call with a
/// deterministic scoring function"). Same transcript in, same score out —
/// which also makes the judge demo reproducible. Tested in PitchScorerTests.
enum PitchScorer {
    /// FBLA presentations run 7 minutes; conversational-but-projected pace.
    static let idealWPM = 130.0...165.0
    static let fillers = [
        "um", "uh", "like", "you know", "so", "basically",
        "actually", "literally", "kind of", "i mean",
    ]

    static func score(segments: [TranscriptSegment], duration: TimeInterval) -> PracticeScore {
        let transcript = segments.map(\.text).joined(separator: " ")
        let lowered = " " + transcript.lowercased()
            .replacingOccurrences(of: "[^a-z' ]", with: " ", options: .regularExpression) + " "
        let words = lowered.split(separator: " ")
        let minutes = max(duration / 60, 0.05)
        let wpm = Double(words.count) / minutes

        var breakdown: [String: Int] = [:]
        for filler in fillers {
            let needle = " \(filler) "
            var count = 0
            var searchRange = lowered.startIndex..<lowered.endIndex
            while let r = lowered.range(of: needle, range: searchRange) {
                count += 1
                // Overlap-safe advance: "you know you know" counts twice.
                searchRange = lowered.index(after: r.lowerBound)..<lowered.endIndex
            }
            if count > 0 { breakdown[filler] = count }
        }
        let fillerCount = breakdown.values.reduce(0, +)

        var longestPause: TimeInterval = 0
        for (a, b) in zip(segments, segments.dropFirst()) {
            longestPause = max(longestPause, b.start - (a.start + a.duration))
        }

        let clarity = segments.isEmpty
            ? 0
            : segments.map(\.confidence).reduce(0, +) / Double(segments.count)

        // --- penalties ---
        var total = 100.0
        let mid = (idealWPM.lowerBound + idealWPM.upperBound) / 2
        let tolerance = (idealWPM.upperBound - idealWPM.lowerBound) / 2
        let pacingDrift = max(0, abs(wpm - mid) - tolerance)
        total -= min(25, pacingDrift * 0.45)

        let fillersPerMinute = Double(fillerCount) / minutes
        total -= min(25, max(0, fillersPerMinute - 2) * 3)

        total -= min(10, max(0, longestPause - 2.5) * 2)
        total -= min(20, max(0, 0.85 - clarity) * 100)

        var tips: [String] = []
        if wpm > idealWPM.upperBound {
            tips.append("You're pacing at \(Int(wpm)) wpm — judges absorb more at 130–165. Breathe at section breaks.")
        } else if wpm < idealWPM.lowerBound {
            tips.append("Pace is \(Int(wpm)) wpm — pick up energy so the 7-minute window covers your full outline.")
        }
        if fillersPerMinute > 2, let worst = breakdown.max(by: { $0.value < $1.value }) {
            tips.append("\"\(worst.key)\" appeared \(worst.value) times. Swap fillers for a silent beat — it reads as confidence.")
        }
        if longestPause > 2.5 {
            tips.append("Longest pause was \(String(format: "%.1f", longestPause))s. If that was a transition, script the bridge sentence.")
        }
        if clarity < 0.85 && !segments.isEmpty {
            tips.append("Some words came through muddy. Project to the back of the room and finish word endings.")
        }
        if tips.isEmpty {
            tips.append("Strong delivery. Run it twice more for consistency, then rehearse Q&A from docs/PLANNING.md.")
        }

        return PracticeScore(
            wordsPerMinute: (wpm * 10).rounded() / 10,
            fillerCount: fillerCount,
            fillerBreakdown: breakdown,
            clarity: (clarity * 100).rounded() / 100,
            longestPause: (longestPause * 10).rounded() / 10,
            total: Int(max(0, min(100, total)).rounded()),
            tips: tips
        )
    }
}
