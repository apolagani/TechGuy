import SwiftUI
import SwiftData

struct SettingsSheet: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    @State private var confirmReset = false

    var body: some View {
        NavigationStack {
            ZStack {
                DS.backgroundGradient.ignoresSafeArea()
                ScrollView {
                    VStack(alignment: .leading, spacing: DS.Spacing.md) {
                        experienceCard
                        dataCard
                        developerCard
                        aboutCard
                    }
                    .padding(DS.Spacing.md)
                }
                .scrollIndicators(.hidden)
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                        .fontWeight(.bold)
                }
            }
        }
        .confirmationDialog(
            "Reset demo data?",
            isPresented: $confirmReset,
            titleVisibility: .visible
        ) {
            Button("Erase profile, RSVPs, badges", role: .destructive) {
                app.resetDemo()
                dismiss()
            }
        } message: {
            Text("Wipes everything stored on this device and returns to onboarding. The seeded demo world is unaffected.")
        }
    }

    private var experienceCard: some View {
        @Bindable var settings = app.settings
        return GlassCard {
            VStack(alignment: .leading, spacing: DS.Spacing.xs) {
                Text("EXPERIENCE")
                    .font(DS.Typo.micro)
                    .foregroundStyle(DS.Palette.fblaGold)
                Toggle("Haptic feedback", isOn: $settings.hapticsEnabled)
                Toggle("Reduce effects (skip 3D & tilt)", isOn: $settings.reduceEffects)
                Toggle("Follow system light/dark", isOn: $settings.followSystemAppearance)
                Text("System Reduce Motion is always respected — these are extra manual brakes.")
                    .font(DS.Typo.micro)
                    .foregroundStyle(DS.Palette.textTertiary)
            }
            .font(DS.Typo.subBody)
            .foregroundStyle(DS.Palette.textPrimary)
            .tint(DS.Palette.fblaBlue)
        }
    }

    private var dataCard: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: DS.Spacing.xs) {
                Text("YOUR DATA")
                    .font(DS.Typo.micro)
                    .foregroundStyle(DS.Palette.fblaGold)
                Text("Profile and activity live on this device (SwiftData, protected by iOS file encryption). Session token lives in the Keychain. Nothing leaves the phone.")
                    .font(DS.Typo.caption)
                    .foregroundStyle(DS.Palette.textSecondary)
                ShareLink(item: exportJSON(), preview: SharePreview("Pulse data export")) {
                    Label("Export my data (JSON)", systemImage: "square.and.arrow.up")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(PulseButtonStyle(kind: .glass, fullWidth: true))
                Button {
                    confirmReset = true
                } label: {
                    Label("Reset demo data", systemImage: "trash")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(PulseButtonStyle(kind: .destructive, fullWidth: true))
            }
        }
    }

    private var developerCard: some View {
        @Bindable var settings = app.settings
        return GlassCard(variant: .flat) {
            VStack(alignment: .leading, spacing: DS.Spacing.xs) {
                Text("DEVELOPER / DEMO")
                    .font(DS.Typo.micro)
                    .foregroundStyle(DS.Palette.fblaGold)
                Toggle("Simulate network failures", isOn: $settings.simulateFailures)
                Text("Every third write fails so judges can watch the optimistic update roll back with a toast.")
                    .font(DS.Typo.micro)
                    .foregroundStyle(DS.Palette.textTertiary)
            }
            .font(DS.Typo.subBody)
            .foregroundStyle(DS.Palette.textPrimary)
            .tint(DS.Palette.fblaBlue)
        }
    }

    private var aboutCard: some View {
        GlassCard(variant: .flat) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: DS.Spacing.xs) {
                    PulseMark(size: 30)
                    VStack(alignment: .leading, spacing: 0) {
                        Text("Pulse 1.0")
                            .font(DS.Typo.body.weight(.bold))
                            .foregroundStyle(DS.Palette.textPrimary)
                        Text("FBLA Mobile Application Development · 2025–26")
                            .font(DS.Typo.micro)
                            .foregroundStyle(DS.Palette.textTertiary)
                    }
                }
                Text("Built natively in SwiftUI with zero third-party dependencies. Architecture, accessibility audit, and citations live in /docs.")
                    .font(DS.Typo.caption)
                    .foregroundStyle(DS.Palette.textSecondary)
            }
        }
    }

    /// Data-portability export (rubric: data handling) — every user-owned
    /// row, pretty-printed.
    private func exportJSON() -> String {
        var payload: [String: Any] = [:]
        if let profile = try? app.context.fetch(FetchDescriptor<PersistedProfile>()).first {
            payload["profile"] = [
                "name": profile.name,
                "email": profile.email,
                "chapterId": profile.chapterId,
                "grade": profile.gradeRaw,
                "skills": profile.skills,
                "bio": profile.bio,
            ]
        }
        let rsvps = (try? app.context.fetch(FetchDescriptor<PersistedRSVP>())) ?? []
        payload["rsvps"] = rsvps.map { ["eventId": $0.eventId, "status": $0.statusRaw] }
        let sessions = (try? app.context.fetch(FetchDescriptor<PersistedPracticeSession>())) ?? []
        payload["practiceSessions"] = sessions.map {
            ["event": $0.eventName, "score": $0.total, "wpm": $0.wpm, "date": Fmt.full.string(from: $0.date)]
        }
        let achievements = (try? app.context.fetch(FetchDescriptor<PersistedAchievement>())) ?? []
        payload["achievements"] = achievements.map(\.kindRaw)
        let connections = (try? app.context.fetch(FetchDescriptor<PersistedConnection>())) ?? []
        payload["connections"] = connections.map { ["name": $0.displayName, "kind": $0.kindRaw] }

        guard let data = try? JSONSerialization.data(withJSONObject: payload, options: [.prettyPrinted, .sortedKeys]),
              let string = String(data: data, encoding: .utf8)
        else { return "{}" }
        return string
    }
}
