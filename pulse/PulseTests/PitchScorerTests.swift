import Testing
import Foundation
@testable import Pulse

@Suite("Pitch Coach deterministic scorer")
struct PitchScorerTests {
    /// Builds segments at a given words-per-minute with uniform confidence.
    private func segments(text: String, wpm: Double, confidence: Double = 0.95) -> ([TranscriptSegment], TimeInterval) {
        let words = text.split(separator: " ").map(String.init)
        let perWord = 60.0 / wpm
        var cursor = 0.0
        var result: [TranscriptSegment] = []
        for word in words {
            result.append(TranscriptSegment(text: word, start: cursor, duration: perWord * 0.9, confidence: confidence))
            cursor += perWord
        }
        return (result, cursor)
    }

    @Test func cleanDeliveryScoresHigh() {
        let text = Array(repeating: "judges welcome to pulse the member engagement platform", count: 12)
            .joined(separator: " ")
        let (segs, duration) = segments(text: text, wpm: 150)
        let score = PitchScorer.score(segments: segs, duration: duration)
        #expect(score.total >= 90)
        #expect(score.fillerCount == 0)
        #expect(abs(score.wordsPerMinute - 150) < 8)
    }

    @Test func fillersArePenalizedAndCounted() {
        let text = Array(repeating: "um so we like built this app um you know", count: 8)
            .joined(separator: " ")
        let (segs, duration) = segments(text: text, wpm: 150)
        let score = PitchScorer.score(segments: segs, duration: duration)
        #expect(score.fillerCount > 10)
        #expect(score.fillerBreakdown["um"] ?? 0 >= 16)
        #expect(score.fillerBreakdown["you know"] ?? 0 >= 8)
        #expect(score.total < 85)
        #expect(score.tips.contains { $0.contains("appeared") })
    }

    @Test func rushedPaceGetsPacingTip() {
        let text = Array(repeating: "rapid fire delivery with no air whatsoever", count: 20).joined(separator: " ")
        let (segs, duration) = segments(text: text, wpm: 230)
        let score = PitchScorer.score(segments: segs, duration: duration)
        #expect(score.tips.contains { $0.contains("wpm") })
        #expect(score.total < 95)
    }

    @Test func longPauseDetected() {
        var (segs, duration) = segments(text: "strong opening statement here", wpm: 150)
        // Inject a 4-second gap before a closing segment.
        let tail = TranscriptSegment(text: "conclusion", start: duration + 4.0, duration: 0.4, confidence: 0.95)
        segs.append(tail)
        duration = tail.start + tail.duration
        let score = PitchScorer.score(segments: segs, duration: duration)
        #expect(score.longestPause >= 3.9)
        #expect(score.tips.contains { $0.contains("pause") })
    }

    @Test func deterministic() {
        let (segs, duration) = segments(text: "same input same output every single time", wpm: 140)
        let a = PitchScorer.score(segments: segs, duration: duration)
        let b = PitchScorer.score(segments: segs, duration: duration)
        #expect(a == b)
    }
}
