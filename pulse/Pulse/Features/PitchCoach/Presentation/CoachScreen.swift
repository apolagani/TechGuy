import SwiftUI
import SwiftData
import Charts
import Observation

@MainActor
@Observable
final class CoachViewModel {
    enum Stage {
        case overview, recording, result
    }

    var stage: Stage = .overview
    var eventName: String
    let recorder = RehearsalRecorder()
    private(set) var sessions: [PersistedPracticeSession] = []
    private(set) var lastResult: PracticeSession?

    private unowned let app: AppModel

    init(app: AppModel, eventName: String?) {
        self.app = app
        self.eventName = eventName ?? "Mobile Application Development"
        loadSessions()
    }

    func loadSessions() {
        var descriptor = FetchDescriptor<PersistedPracticeSession>()
        descriptor.sortBy = [SortDescriptor(\.date, order: .forward)]
        sessions = (try? app.context.fetch(descriptor)) ?? []
    }

    func startLive() async {
        stage = .recording
        await recorder.startLive()
        if recorder.phase == .denied {
            stage = .overview
            app.toasts.show("Mic or speech access is off. Use the demo rehearsal, or enable access in Settings.", style: .error)
        }
    }

    func startScripted() {
        stage = .recording
        recorder.startScripted()
    }

    func stopAndScore() async {
        let result = await recorder.finish()
        guard !result.segments.isEmpty || !result.transcript.isEmpty else {
            stage = .overview
            app.toasts.show("Didn't catch any speech — try again closer to the mic.", style: .error)
            return
        }
        let score = PitchScorer.score(segments: result.segments, duration: result.duration)
        lastResult = PracticeSession(
            id: UUID().uuidString,
            eventName: eventName,
            date: .now,
            duration: result.duration,
            transcript: result.transcript,
            score: score
        )
        stage = .result
        Haptics.success()
    }

    func cancelRecording() {
        recorder.cancel()
        stage = .overview
    }

    func saveResult() {
        guard let lastResult else { return }
        app.context.insert(PersistedPracticeSession(session: lastResult))
        try? app.context.save()
        loadSessions()
        app.evaluateCountBadges()
        app.toasts.show("Session saved — trend updated", style: .success)
        stage = .overview
    }

    func discardResult() {
        lastResult = nil
        stage = .overview
    }
}

struct CoachScreen: View {
    var prefilledEventName: String? = nil
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    @State private var vm: CoachViewModel?

    var body: some View {
        NavigationStack {
            ZStack {
                DS.backgroundGradient.ignoresSafeArea()
                if let vm {
                    switch vm.stage {
                    case .overview: overview(vm)
                    case .recording: recording(vm)
                    case .result: result(vm)
                    }
                }
            }
            .navigationTitle("Pitch Coach")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") {
                        vm?.cancelRecording()
                        dismiss()
                    }
                }
            }
        }
        .interactiveDismissDisabled(vm?.stage == .recording)
        .onAppear {
            if vm == nil { vm = CoachViewModel(app: app, eventName: prefilledEventName) }
        }
    }

    // MARK: Overview

    private func overview(_ vm: CoachViewModel) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.Spacing.md) {
                GlassCard(variant: .elevated) {
                    VStack(alignment: .leading, spacing: DS.Spacing.sm) {
                        Label("AI PRACTICE JUDGE", systemImage: "waveform.and.mic")
                            .font(DS.Typo.micro)
                            .foregroundStyle(DS.Palette.accentCyan)
                        Text("Rehearse out loud. Get scored on pacing, fillers, clarity, and pauses — before a judge does it for real.")
                            .font(DS.Typo.body)
                            .foregroundStyle(DS.Palette.textPrimary)
                        eventPicker(vm)
                        Button {
                            Task { await vm.startLive() }
                        } label: {
                            Label("Record rehearsal", systemImage: "mic.fill")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(PulseButtonStyle(kind: .primary, fullWidth: true))
                        Button {
                            vm.startScripted()
                        } label: {
                            Label("Run demo rehearsal", systemImage: "play.circle")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(PulseButtonStyle(kind: .glass, fullWidth: true))
                        Text("Audio and transcript stay on this device.")
                            .font(DS.Typo.micro)
                            .foregroundStyle(DS.Palette.textTertiary)
                    }
                }

                if vm.sessions.count >= 2 {
                    trendCard(vm)
                }
                if !vm.sessions.isEmpty {
                    historyList(vm)
                } else {
                    EmptyStateView(symbol: "mic", message: "Your first rehearsal starts your trend line.")
                }
            }
            .padding(DS.Spacing.md)
        }
        .scrollIndicators(.hidden)
    }

    private func eventPicker(_ vm: CoachViewModel) -> some View {
        Menu {
            ForEach(SeedFactory.competitiveEventNames, id: \.self) { name in
                Button(name) { vm.eventName = name }
            }
        } label: {
            HStack {
                Text(vm.eventName)
                    .font(DS.Typo.subBody.weight(.semibold))
                    .foregroundStyle(DS.Palette.textPrimary)
                Image(systemName: "chevron.up.chevron.down")
                    .font(.system(size: 11))
                    .foregroundStyle(DS.Palette.textTertiary)
            }
            .padding(.horizontal, DS.Spacing.sm)
            .padding(.vertical, 8)
            .background(DS.Palette.glassWhite, in: Capsule())
        }
        .accessibilityLabel("Practicing for \(vm.eventName)")
    }

    private func trendCard(_ vm: CoachViewModel) -> some View {
        GlassCard {
            VStack(alignment: .leading, spacing: DS.Spacing.xs) {
                Text("SCORE TREND")
                    .font(DS.Typo.micro)
                    .foregroundStyle(DS.Palette.fblaGold)
                Chart(vm.sessions, id: \.id) { session in
                    LineMark(
                        x: .value("Date", session.date),
                        y: .value("Score", session.total)
                    )
                    .foregroundStyle(DS.Palette.accentCyan)
                    .interpolationMethod(.catmullRom)
                    PointMark(
                        x: .value("Date", session.date),
                        y: .value("Score", session.total)
                    )
                    .foregroundStyle(DS.Palette.fblaGold)
                }
                .chartYScale(domain: 0...100)
                .frame(height: 150)
                .accessibilityLabel("Line chart of rehearsal scores over time, latest \(vm.sessions.last?.total ?? 0) out of 100")
            }
        }
    }

    private func historyList(_ vm: CoachViewModel) -> some View {
        GlassCard(variant: .flat) {
            VStack(alignment: .leading, spacing: DS.Spacing.xs) {
                Text("PAST SESSIONS")
                    .font(DS.Typo.micro)
                    .foregroundStyle(DS.Palette.textSecondary)
                ForEach(vm.sessions.reversed(), id: \.id) { session in
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(session.eventName)
                                .font(DS.Typo.subBody.weight(.semibold))
                                .foregroundStyle(DS.Palette.textPrimary)
                            Text("\(Fmt.monthDay.string(from: session.date)) · \(Int(session.wpm)) wpm · \(session.fillerCount) fillers")
                                .font(DS.Typo.micro)
                                .foregroundStyle(DS.Palette.textTertiary)
                        }
                        Spacer()
                        Text("\(session.total)")
                            .font(.system(size: 20, weight: .bold).monospacedDigit())
                            .foregroundStyle(scoreColor(session.total))
                    }
                    .padding(.vertical, 4)
                    .accessibilityElement(children: .combine)
                }
            }
        }
    }

    // MARK: Recording

    private func recording(_ vm: CoachViewModel) -> some View {
        VStack(spacing: DS.Spacing.lg) {
            Chip(
                text: vm.recorder.mode == .scripted ? "Demo rehearsal" : "On-device transcription",
                symbol: vm.recorder.mode == .scripted ? "play.circle" : "lock.shield",
                tint: DS.Palette.accentCyan
            )
            Text(timerText(vm.recorder.elapsed))
                .font(DS.Typo.timer)
                .foregroundStyle(DS.Palette.textPrimary)
                .accessibilityLabel("Elapsed \(Int(vm.recorder.elapsed)) seconds")

            WaveformView(levels: vm.recorder.levels, active: vm.recorder.phase == .recording)
                .frame(height: 90)
                .padding(.horizontal, DS.Spacing.lg)

            ScrollView {
                Text(vm.recorder.partialTranscript.isEmpty ? "Listening…" : vm.recorder.partialTranscript)
                    .font(DS.Typo.body)
                    .foregroundStyle(DS.Palette.textSecondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(DS.Spacing.md)
            }
            .frame(maxHeight: 180)
            .glassChrome(cornerRadius: DS.Radius.lg)
            .padding(.horizontal, DS.Spacing.lg)

            Spacer()

            Button {
                Task { await vm.stopAndScore() }
            } label: {
                ZStack {
                    Circle()
                        .fill(DS.Palette.danger)
                        .frame(width: 76, height: 76)
                        .shadow(color: DS.Palette.danger.opacity(0.6), radius: 18)
                    RoundedRectangle(cornerRadius: 6)
                        .fill(.white)
                        .frame(width: 26, height: 26)
                }
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Stop and score rehearsal")
            .padding(.bottom, DS.Spacing.xl)
        }
        .padding(.top, DS.Spacing.xl)
    }

    // MARK: Result

    private func result(_ vm: CoachViewModel) -> some View {
        ScrollView {
            VStack(spacing: DS.Spacing.md) {
                if let session = vm.lastResult {
                    scoreRing(session.score.total)
                    HStack(spacing: DS.Spacing.xs) {
                        StatTile(value: "\(Int(session.score.wordsPerMinute))", label: "Words/min",
                                 tint: DS.Palette.accentCyan)
                        StatTile(value: "\(session.score.fillerCount)", label: "Fillers",
                                 tint: DS.Palette.accentMagenta)
                        StatTile(value: "\(Int(session.score.clarity * 100))%", label: "Clarity",
                                 tint: DS.Palette.success)
                        StatTile(value: String(format: "%.1fs", session.score.longestPause), label: "Max pause",
                                 tint: DS.Palette.warning)
                    }
                    if !session.score.fillerBreakdown.isEmpty {
                        GlassCard(variant: .flat) {
                            VStack(alignment: .leading, spacing: DS.Spacing.xs) {
                                Text("FILLER WORDS")
                                    .font(DS.Typo.micro)
                                    .foregroundStyle(DS.Palette.textSecondary)
                                FlowLayout(spacing: 6) {
                                    ForEach(session.score.fillerBreakdown.sorted { $0.value > $1.value }, id: \.key) { filler, count in
                                        Chip(text: "\(filler) ×\(count)", tint: DS.Palette.accentMagenta)
                                    }
                                }
                            }
                        }
                    }
                    GlassCard {
                        VStack(alignment: .leading, spacing: DS.Spacing.xs) {
                            Text("COACH NOTES")
                                .font(DS.Typo.micro)
                                .foregroundStyle(DS.Palette.fblaGold)
                            ForEach(session.score.tips, id: \.self) { tip in
                                HStack(alignment: .top, spacing: 8) {
                                    Image(systemName: "lightbulb.fill")
                                        .font(.system(size: 12))
                                        .foregroundStyle(DS.Palette.fblaGold)
                                        .padding(.top, 3)
                                    Text(tip)
                                        .font(DS.Typo.subBody)
                                        .foregroundStyle(DS.Palette.textPrimary)
                                }
                            }
                        }
                    }
                    DisclosureGroup {
                        Text(session.transcript)
                            .font(DS.Typo.caption)
                            .foregroundStyle(DS.Palette.textSecondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.top, DS.Spacing.xs)
                    } label: {
                        Text("Transcript")
                            .font(DS.Typo.subBody.weight(.semibold))
                            .foregroundStyle(DS.Palette.textPrimary)
                    }
                    .padding(DS.Spacing.md)
                    .glassChrome(cornerRadius: DS.Radius.md)

                    HStack(spacing: DS.Spacing.xs) {
                        Button("Discard") { vm.discardResult() }
                            .buttonStyle(PulseButtonStyle(kind: .glass, fullWidth: true))
                        Button("Save session") { vm.saveResult() }
                            .buttonStyle(PulseButtonStyle(kind: .primary, fullWidth: true))
                    }
                }
            }
            .padding(DS.Spacing.md)
        }
        .scrollIndicators(.hidden)
    }

    private func scoreRing(_ total: Int) -> some View {
        ZStack {
            Circle()
                .stroke(DS.Palette.glassWhite, lineWidth: 12)
            Circle()
                .trim(from: 0, to: CGFloat(total) / 100)
                .stroke(
                    AngularGradient(colors: [DS.Palette.accentCyan, DS.Palette.fblaBlueLight, DS.Palette.fblaGold],
                                    center: .center),
                    style: StrokeStyle(lineWidth: 12, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
            VStack(spacing: 0) {
                Text("\(total)")
                    .font(.system(size: 44, weight: .bold).monospacedDigit())
                    .foregroundStyle(scoreColor(total))
                Text("of 100")
                    .font(DS.Typo.micro)
                    .foregroundStyle(DS.Palette.textTertiary)
            }
        }
        .frame(width: 150, height: 150)
        .padding(.top, DS.Spacing.sm)
        .accessibilityLabel("Rehearsal score \(total) out of 100")
    }

    private func timerText(_ elapsed: TimeInterval) -> String {
        String(format: "%d:%02d", Int(elapsed) / 60, Int(elapsed) % 60)
    }

    private func scoreColor(_ total: Int) -> Color {
        switch total {
        case 80...: return DS.Palette.success
        case 55..<80: return DS.Palette.fblaGold
        default: return DS.Palette.danger
        }
    }
}
