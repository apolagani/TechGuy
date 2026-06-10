import Foundation
import AVFoundation
import Speech
import Observation

struct RecordingResult: Sendable {
    var segments: [TranscriptSegment]
    var duration: TimeInterval
    var transcript: String
    var wasScripted: Bool
}

/// Captures a rehearsal two ways:
///   • `.live` — microphone + on-device SFSpeechRecognizer streaming partials,
///     with RMS metering feeding the waveform. Audio and transcript never
///     leave the device (the privacy answer in Q&A prep).
///   • `.scripted` — a canned rehearsal that "plays" in real time. This is the
///     guaranteed demo path: venue wifi, simulator, or a denied mic permission
///     can't kill the Pitch Coach segment of the presentation.
@MainActor
@Observable
final class RehearsalRecorder {

    enum Phase: Equatable {
        case idle
        case requesting
        case recording
        case processing
        case denied
    }

    enum Mode { case live, scripted }

    private(set) var phase: Phase = .idle
    private(set) var mode: Mode = .live
    private(set) var elapsed: TimeInterval = 0
    /// Rolling window of recent input levels (0...1) for the waveform view.
    private(set) var levels: [Float] = Array(repeating: 0.04, count: 56)
    private(set) var partialTranscript = ""

    private var engine: AVAudioEngine?
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var recognitionTask: SFSpeechRecognitionTask?
    private var latestSegments: [TranscriptSegment] = []
    private var startedAt: Date?
    private var ticker: Timer?
    private var scriptedScript: [TranscriptSegment] = []

    // MARK: Start

    func startLive() async {
        phase = .requesting
        let speechOK = await Self.requestSpeechAuthorization()
        let micOK = await AVAudioApplication.requestRecordPermission()
        guard speechOK, micOK else {
            phase = .denied
            return
        }
        do {
            try beginLiveCapture()
            mode = .live
            beginTicker()
            phase = .recording
        } catch {
            phase = .denied
        }
    }

    func startScripted() {
        mode = .scripted
        scriptedScript = Self.demoScript()
        latestSegments = []
        beginTicker()
        phase = .recording
    }

    // MARK: Stop

    func finish() async -> RecordingResult {
        phase = .processing
        ticker?.invalidate()
        ticker = nil
        let duration = elapsed

        if mode == .scripted {
            let spoken = scriptedScript.filter { $0.start < duration }
            let transcript = spoken.map(\.text).joined(separator: " ")
            reset()
            return RecordingResult(segments: spoken, duration: duration, transcript: transcript, wasScripted: true)
        }

        engine?.stop()
        engine?.inputNode.removeTap(onBus: 0)
        request?.endAudio()
        // Grace period: the recognizer finalizes confidences shortly after
        // endAudio. Partials carry confidence 0, so this wait matters.
        try? await Task.sleep(for: .milliseconds(700))
        recognitionTask?.cancel()
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)

        var segments = latestSegments
        if segments.allSatisfy({ $0.confidence < 0.01 }) {
            // Never got a finalized result — score with a neutral clarity
            // instead of punishing the speaker for the recognizer's timing.
            segments = segments.map {
                TranscriptSegment(text: $0.text, start: $0.start, duration: $0.duration, confidence: 0.9)
            }
        }
        let transcript = segments.map(\.text).joined(separator: " ")
        reset()
        return RecordingResult(segments: segments, duration: duration, transcript: transcript, wasScripted: false)
    }

    func cancel() {
        ticker?.invalidate()
        ticker = nil
        engine?.stop()
        engine?.inputNode.removeTap(onBus: 0)
        recognitionTask?.cancel()
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        reset()
    }

    private func reset() {
        engine = nil
        request = nil
        recognitionTask = nil
        startedAt = nil
        elapsed = 0
        partialTranscript = ""
        latestSegments = []
        levels = Array(repeating: 0.04, count: 56)
        phase = .idle
    }

    // MARK: Live capture plumbing

    private func beginLiveCapture() throws {
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.record, mode: .measurement, options: .duckOthers)
        try session.setActive(true, options: .notifyOthersOnDeactivation)

        guard let recognizer = SFSpeechRecognizer(locale: Locale(identifier: "en-US")),
              recognizer.isAvailable
        else {
            throw BackendError(message: "Speech recognizer unavailable")
        }

        let engine = AVAudioEngine()
        let request = SFSpeechAudioBufferRecognitionRequest()
        request.shouldReportPartialResults = true
        if recognizer.supportsOnDeviceRecognition {
            request.requiresOnDeviceRecognition = true
        }

        recognitionTask = recognizer.recognitionTask(with: request) { [weak self] result, _ in
            guard let result else { return }
            let segments = result.bestTranscription.segments.map {
                TranscriptSegment(
                    text: $0.substring,
                    start: $0.timestamp,
                    duration: $0.duration,
                    confidence: Double($0.confidence)
                )
            }
            let text = result.bestTranscription.formattedString
            Task { @MainActor [weak self] in
                self?.latestSegments = segments
                self?.partialTranscript = text
            }
        }

        let input = engine.inputNode
        let format = input.outputFormat(forBus: 0)
        input.installTap(onBus: 0, bufferSize: 1024, format: format) { [weak self] buffer, _ in
            request.append(buffer)
            let level = Self.rmsLevel(buffer)
            Task { @MainActor [weak self] in
                self?.pushLevel(level)
            }
        }

        engine.prepare()
        try engine.start()
        self.engine = engine
        self.request = request
    }

    private static func rmsLevel(_ buffer: AVAudioPCMBuffer) -> Float {
        guard let channel = buffer.floatChannelData?[0] else { return 0 }
        let frames = Int(buffer.frameLength)
        guard frames > 0 else { return 0 }
        var sum: Float = 0
        for i in 0..<frames {
            sum += channel[i] * channel[i]
        }
        let rms = sqrt(sum / Float(frames))
        return min(1, rms * 14)
    }

    private func pushLevel(_ level: Float) {
        levels.removeFirst()
        // Fast attack, slow decay — reads like a real meter.
        let previous = levels.last ?? 0
        levels.append(level > previous ? level : previous * 0.82 + level * 0.18)
    }

    private func beginTicker() {
        startedAt = Date()
        ticker = Timer.scheduledTimer(withTimeInterval: 0.05, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.tick()
            }
        }
    }

    private func tick() {
        guard let startedAt else { return }
        elapsed = Date().timeIntervalSince(startedAt)
        guard mode == .scripted else { return }
        // Reveal the demo script in sync with its timestamps + synthesize a
        // plausible voice level.
        let spoken = scriptedScript.filter { $0.start <= elapsed }
        partialTranscript = spoken.map(\.text).joined(separator: " ")
        let speaking = scriptedScript.contains { $0.start <= elapsed && elapsed <= $0.start + $0.duration }
        let base: Float = speaking ? 0.45 : 0.06
        let wobble = Float(sin(elapsed * 9) * 0.18 + sin(elapsed * 23) * 0.08)
        pushLevel(max(0.03, base + (speaking ? wobble : 0)))
    }

    private static func requestSpeechAuthorization() async -> Bool {
        await withCheckedContinuation { continuation in
            SFSpeechRecognizer.requestAuthorization { status in
                continuation.resume(returning: status == .authorized)
            }
        }
    }

    // MARK: Demo script

    /// ~50s rehearsal with deliberate flaws (fillers, one long pause) so the
    /// scorer has something real to coach on during a demo.
    private static func demoScript() -> [TranscriptSegment] {
        let sentences: [(String, Double)] = [
            ("Good morning judges um my name is Ani and this is Pulse", 0.4),
            ("the member engagement app we designed for the future of FBLA", 0.5),
            ("um every member you meet this week keeps their deadlines profiles and chapter news in five different places", 0.8),
            ("Pulse brings them into one feed driven home", 3.1),
            ("we built it natively in SwiftUI using clean architecture so the domain logic is fully unit tested", 0.5),
            ("like the calendar detects conflicts before you double book your prelim slot", 0.6),
            ("our pitch coach feature scored this exact rehearsal you are hearing right now", 0.7),
            ("and basically every screen you will see meets WCAG contrast and VoiceOver requirements", 0.6),
            ("we would love to show you the radar so let's dive in", 0.3),
        ]
        var segments: [TranscriptSegment] = []
        var cursor: TimeInterval = 0.6
        var rng = SplitMix64(seed: 0xC0AC4)
        for (sentence, pauseAfter) in sentences {
            for word in sentence.split(separator: " ") {
                let duration = 0.24 + rng.double01() * 0.14
                segments.append(TranscriptSegment(
                    text: String(word),
                    start: cursor,
                    duration: duration,
                    confidence: 0.88 + rng.double01() * 0.1
                ))
                cursor += duration + 0.04
            }
            cursor += pauseAfter
        }
        return segments
    }
}
