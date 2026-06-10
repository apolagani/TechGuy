import SwiftUI
import SceneKit
import Observation

/// First-run flow (PRD §16 step 17): 3D splash → role → validated profile
/// form → feature tour that narrates how Pulse maps to the FBLA prompt →
/// permissions primer. Target: done in under 90 seconds (PRD §18.8).
@MainActor
@Observable
final class OnboardingModel {
    enum Step: Int, CaseIterable {
        case splash, role, profile, tour, finish
    }

    var step: Step = .splash
    var role: MemberRole = .member
    var mentorInterest: MentorInterest = .mentee
    var name = ""
    var email = ""
    var pronouns = ""
    var chapterId = ""
    var grade: GradeLevel = .junior
    var birthdate = Calendar.current.date(byAdding: .year, value: -16, to: .now) ?? .now
    var skills: Set<String> = []
    private(set) var chapters: [Chapter] = []
    private(set) var isFinishing = false

    private unowned let app: AppModel

    init(app: AppModel) {
        self.app = app
    }

    func loadChapters() async {
        chapters = ((try? await app.repos.members.chapters()) ?? [])
            .filter { $0.id != World.hqChapterId }
    }

    var nameError: String? { name.isEmpty ? nil : Validate.personName(name) }
    var emailError: String? {
        email.isEmpty ? nil : (Validate.email(email) ?? Semantic.schoolEmail(email, chapters: chapters))
    }
    var chapterError: String? {
        chapterId.isEmpty ? nil : Semantic.chapterMatchesEmail(chapterId: chapterId, email: email, chapters: chapters)
    }
    var birthdateError: String? { Semantic.birthdate(birthdate) }

    var profileComplete: Bool {
        !name.isEmpty && !email.isEmpty && !chapterId.isEmpty
            && Validate.personName(name) == nil
            && Validate.email(email) == nil
            && Semantic.schoolEmail(email, chapters: chapters) == nil
            && chapterError == nil
            && birthdateError == nil
    }

    /// The judge-friendly shortcut: a pre-validated demo identity.
    func fillDemoProfile() {
        name = "Ani Polagani"
        pronouns = "he/him"
        chapterId = chapters.first?.id ?? "ch-0"
        email = "ani.polagani@students.\(chapters.first?.emailDomains.first ?? "centennialpeaks.k12.nv.us")"
        grade = .senior
        role = .officer
        mentorInterest = .both
        skills = ["Coding", "Public Speaking", "Leadership"]
        Haptics.success()
    }

    /// Email domain implies a chapter — pre-select it (PRD §8.2 in reverse).
    func suggestChapterFromEmail() {
        guard let domain = email.split(separator: "@").last.map(String.init)?.lowercased(),
              let owner = chapters.first(where: { $0.emailDomains.contains(domain) })
        else { return }
        chapterId = owner.id
    }

    func finish() async {
        guard profileComplete, !isFinishing else { return }
        isFinishing = true
        let profile = PersistedProfile(
            name: name.trimmingCharacters(in: .whitespaces),
            pronouns: pronouns.isEmpty ? nil : pronouns,
            email: email.trimmingCharacters(in: .whitespaces).lowercased(),
            chapterId: chapterId,
            state: chapters.first { $0.id == chapterId }?.state ?? "NV",
            gradeRaw: grade.rawValue,
            roleRaw: role.rawValue,
            skills: Array(skills).sorted(),
            lookingForRaw: mentorInterest == .mentee || mentorInterest == .both
                ? [LookingFor.mentor.rawValue] : [],
            mentorInterestRaw: mentorInterest.rawValue,
            bio: "",
            birthdate: birthdate
        )
        await app.completeOnboarding(profile: profile)
    }
}

struct OnboardingFlow: View {
    @Environment(AppModel.self) private var app
    @State private var vm: OnboardingModel?

    var body: some View {
        ZStack {
            DS.backgroundGradient.ignoresSafeArea()
            if let vm {
                content(vm)
            }
        }
        .onAppear {
            if vm == nil { vm = OnboardingModel(app: app) }
        }
        .task { await vm?.loadChapters() }
    }

    @ViewBuilder
    private func content(_ vm: OnboardingModel) -> some View {
        VStack(spacing: 0) {
            if vm.step != .splash {
                progressDots(vm)
                    .padding(.top, DS.Spacing.sm)
            }
            switch vm.step {
            case .splash: SplashStep(vm: vm)
            case .role: RoleStep(vm: vm)
            case .profile: ProfileStep(vm: vm)
            case .tour: TourStep(vm: vm)
            case .finish: FinishStep(vm: vm)
            }
        }
        .animation(DS.Spring.soft, value: vm.step)
    }

    private func progressDots(_ vm: OnboardingModel) -> some View {
        HStack(spacing: 6) {
            ForEach(OnboardingModel.Step.allCases.dropFirst(), id: \.rawValue) { step in
                Capsule()
                    .fill(step.rawValue <= vm.step.rawValue ? DS.Palette.fblaBlueLight : DS.Palette.glassWhite)
                    .frame(width: step == vm.step ? 22 : 8, height: 6)
            }
        }
        .animation(DS.Spring.standard, value: vm.step)
        .accessibilityLabel("Step \(vm.step.rawValue) of 4")
    }
}

// MARK: - Steps

private struct SplashStep: View {
    @Bindable var vm: OnboardingModel
    @Environment(AppModel.self) private var app
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var scene = PulseScenes.diamondScene(spin: true)

    var body: some View {
        VStack(spacing: DS.Spacing.lg) {
            Spacer()
            if reduceMotion || app.settings.reduceEffects {
                PulseMark(size: 130)
            } else {
                SceneKitView(scene: scene)
                    .frame(height: 320)
                    .accessibilityLabel("Rotating 3D FBLA diamond")
            }
            VStack(spacing: DS.Spacing.xs) {
                Text("Pulse")
                    .font(.system(size: 46, weight: .bold))
                    .foregroundStyle(DS.Palette.textPrimary)
                Text("Every member. One heartbeat.\nThe FBLA engagement app.")
                    .font(DS.Typo.body)
                    .foregroundStyle(DS.Palette.textSecondary)
                    .multilineTextAlignment(.center)
            }
            Spacer()
            VStack(spacing: DS.Spacing.xs) {
                Button("Get started") {
                    PulseScenes.detonateDiamond(in: scene)
                    Haptics.emphasis()
                    Task {
                        try? await Task.sleep(for: .milliseconds(reduceMotion ? 0 : 450))
                        vm.step = .role
                    }
                }
                .buttonStyle(PulseButtonStyle(kind: .primary, fullWidth: true))
                Button("Explore as demo member") {
                    Task {
                        await vm.loadChapters()
                        vm.fillDemoProfile()
                        await vm.finish()
                    }
                }
                .buttonStyle(.pulseQuiet)
            }
            .padding(.horizontal, DS.Spacing.lg)
            .padding(.bottom, DS.Spacing.xl)
        }
    }
}

private struct RoleStep: View {
    @Bindable var vm: OnboardingModel

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.lg) {
            header(title: "What's your role?", subtitle: "Pulse adapts — officers get the Chapter Pulse dashboard.")
            VStack(spacing: DS.Spacing.xs) {
                roleCard(.member, symbol: "person.fill", caption: "Compete, connect, never miss a deadline.")
                roleCard(.officer, symbol: "checkmark.seal.fill", caption: "Everything members get, plus chapter analytics and pinned announcements.")
            }
            Text("Mentorship")
                .font(DS.Typo.caption.weight(.bold))
                .foregroundStyle(DS.Palette.textSecondary)
            FlowLayout(spacing: 6) {
                ForEach(MentorInterest.allCases) { interest in
                    Button {
                        Haptics.selection()
                        vm.mentorInterest = interest
                    } label: {
                        Chip(text: interest.label, tint: DS.Palette.accentCyan,
                             filled: vm.mentorInterest == interest)
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(vm.mentorInterest == interest ? [.isSelected] : [])
                }
            }
            Spacer()
            Button("Continue") { vm.step = .profile }
                .buttonStyle(PulseButtonStyle(kind: .primary, fullWidth: true))
                .padding(.bottom, DS.Spacing.xl)
        }
        .padding(.horizontal, DS.Spacing.lg)
    }

    private func roleCard(_ role: MemberRole, symbol: String, caption: String) -> some View {
        let isSelected = vm.role == role
        return Button {
            Haptics.selection()
            vm.role = role
        } label: {
            HStack(spacing: DS.Spacing.sm) {
                Image(systemName: symbol)
                    .font(.system(size: 22))
                    .foregroundStyle(isSelected ? DS.Palette.fblaGold : DS.Palette.textSecondary)
                VStack(alignment: .leading, spacing: 2) {
                    Text(role.label)
                        .font(DS.Typo.body.weight(.semibold))
                        .foregroundStyle(DS.Palette.textPrimary)
                    Text(caption)
                        .font(DS.Typo.caption)
                        .foregroundStyle(DS.Palette.textSecondary)
                }
                Spacer()
                Image(systemName: isSelected ? "largecircle.fill.circle" : "circle")
                    .foregroundStyle(isSelected ? DS.Palette.fblaBlueLight : DS.Palette.textTertiary)
            }
            .padding(DS.Spacing.md)
            .glassChrome(cornerRadius: DS.Radius.lg)
            .overlay(
                RoundedRectangle(cornerRadius: DS.Radius.lg, style: .continuous)
                    .strokeBorder(isSelected ? DS.Palette.fblaBlueLight : .clear, lineWidth: 1.5)
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(role.label): \(caption)")
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
    }
}

private struct ProfileStep: View {
    @Bindable var vm: OnboardingModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.Spacing.md) {
                header(title: "Build your profile", subtitle: "Your school email verifies your chapter — that's how Pulse keeps the directory real members only.")
                ValidatedField(label: "Full name", text: $vm.name,
                               placeholder: "Ava Tran", error: vm.nameError, contentType: .name)
                ValidatedField(label: "School email", text: $vm.email,
                               placeholder: "you@school.k12.nv.us", error: vm.emailError,
                               keyboard: .emailAddress, contentType: .emailAddress, capitalization: .never)
                    .onChange(of: vm.email) { vm.suggestChapterFromEmail() }
                Button("Use a demo school email") {
                    vm.fillDemoProfile()
                }
                .buttonStyle(.pulseQuiet)

                chapterMenu
                ValidatedField(label: "Pronouns (optional)", text: $vm.pronouns,
                               placeholder: "they/them", capitalization: .never)
                VStack(alignment: .leading, spacing: 6) {
                    Text("Grade")
                        .font(DS.Typo.caption)
                        .foregroundStyle(DS.Palette.textSecondary)
                    Picker("Grade", selection: $vm.grade) {
                        ForEach(GradeLevel.allCases) { Text($0.label).tag($0) }
                    }
                    .pickerStyle(.segmented)
                }
                VStack(alignment: .leading, spacing: 6) {
                    DatePicker("Birthdate", selection: $vm.birthdate, displayedComponents: .date)
                        .foregroundStyle(DS.Palette.textPrimary)
                    if let error = vm.birthdateError {
                        Label(error, systemImage: "exclamationmark.circle.fill")
                            .font(DS.Typo.caption)
                            .foregroundStyle(DS.Palette.danger)
                    }
                }
                skillPicker
                Button("Continue") { vm.step = .tour }
                    .buttonStyle(PulseButtonStyle(kind: .primary, fullWidth: true))
                    .disabled(!vm.profileComplete)
                    .padding(.vertical, DS.Spacing.lg)
            }
            .padding(.horizontal, DS.Spacing.lg)
        }
        .scrollDismissesKeyboard(.interactively)
        .scrollIndicators(.hidden)
    }

    private var chapterMenu: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Chapter")
                .font(DS.Typo.caption)
                .foregroundStyle(DS.Palette.textSecondary)
            Menu {
                ForEach(vm.chapters) { chapter in
                    Button("\(chapter.name) — \(chapter.school)") { vm.chapterId = chapter.id }
                }
            } label: {
                HStack {
                    Text(vm.chapters.first { $0.id == vm.chapterId }?.name ?? "Choose your chapter")
                        .foregroundStyle(vm.chapterId.isEmpty ? DS.Palette.textTertiary : DS.Palette.textPrimary)
                    Spacer()
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.system(size: 12))
                        .foregroundStyle(DS.Palette.textTertiary)
                }
                .padding(.horizontal, DS.Spacing.md)
                .padding(.vertical, 12)
                .background(DS.Palette.glassWhite, in: RoundedRectangle(cornerRadius: DS.Radius.md, style: .continuous))
            }
            if let error = vm.chapterError {
                Label(error, systemImage: "exclamationmark.circle.fill")
                    .font(DS.Typo.caption)
                    .foregroundStyle(DS.Palette.danger)
            }
        }
    }

    private var skillPicker: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Pick up to 4 skills")
                .font(DS.Typo.caption)
                .foregroundStyle(DS.Palette.textSecondary)
            FlowLayout(spacing: 6) {
                ForEach(SeedFactory.skillsPool, id: \.self) { skill in
                    let isOn = vm.skills.contains(skill)
                    Button {
                        Haptics.selection()
                        if isOn {
                            vm.skills.remove(skill)
                        } else if vm.skills.count < 4 {
                            vm.skills.insert(skill)
                        }
                    } label: {
                        Chip(text: skill, tint: DS.Palette.fblaBlueLight, filled: isOn)
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(isOn ? [.isSelected] : [])
                }
            }
        }
    }
}

/// The tour narrates the prompt → feature correlation (rubric: "correlation
/// is explained in the instructions").
private struct TourStep: View {
    @Bindable var vm: OnboardingModel

    private let items: [(String, String, String)] = [
        ("person.text.rectangle", "Member profiles", "Skills, history, privacy controls, and a QR card for in-person networking."),
        ("calendar.badge.clock", "Events & reminders", "Every deadline and competition with smart reminders and conflict detection."),
        ("books.vertical", "FBLA resources", "Guidelines, toolkits, and FAQs — searchable, bookmarkable, offline-ready."),
        ("newspaper", "News feed", "Chapter, state, and national updates in one stream with officer pins."),
        ("square.and.arrow.up.circle", "Social integration", "Instagram, X, LinkedIn, and TikTok wired into every chapter page."),
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.md) {
            header(title: "Five jobs. One app.", subtitle: "The 2025–26 prompt asks for five capabilities — here's where each lives.")
            ScrollView {
                VStack(spacing: DS.Spacing.xs) {
                    ForEach(items, id: \.1) { item in
                        HStack(spacing: DS.Spacing.sm) {
                            Image(systemName: item.0)
                                .font(.system(size: 20))
                                .foregroundStyle(DS.Palette.accentCyan)
                                .frame(width: 40)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(item.1)
                                    .font(DS.Typo.body.weight(.semibold))
                                    .foregroundStyle(DS.Palette.textPrimary)
                                Text(item.2)
                                    .font(DS.Typo.caption)
                                    .foregroundStyle(DS.Palette.textSecondary)
                            }
                            Spacer()
                        }
                        .padding(DS.Spacing.sm)
                        .glassChrome(cornerRadius: DS.Radius.md)
                    }
                }
            }
            .scrollIndicators(.hidden)
            Button("Almost there") { vm.step = .finish }
                .buttonStyle(PulseButtonStyle(kind: .primary, fullWidth: true))
                .padding(.bottom, DS.Spacing.xl)
        }
        .padding(.horizontal, DS.Spacing.lg)
    }
}

private struct FinishStep: View {
    @Bindable var vm: OnboardingModel

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.md) {
            header(title: "Permissions, on your terms", subtitle: "Pulse asks for access only at the moment a feature needs it — never up front.")
            VStack(spacing: DS.Spacing.xs) {
                permissionRow(symbol: "mic.fill", title: "Microphone & Speech",
                              caption: "Only when you start a Pitch Coach rehearsal. Processed on-device.")
                permissionRow(symbol: "calendar", title: "Calendar (write-only)",
                              caption: "Only when you add an event. Pulse can't read your calendar.")
                permissionRow(symbol: "camera.fill", title: "Camera",
                              caption: "Only when you scan a business card.")
                permissionRow(symbol: "bell.badge.fill", title: "Notifications",
                              caption: "Only when you set your first event reminder.")
            }
            Spacer()
            Button(vm.isFinishing ? "Setting up…" : "Enter Pulse") {
                Task { await vm.finish() }
            }
            .buttonStyle(PulseButtonStyle(kind: .primary, fullWidth: true))
            .disabled(vm.isFinishing)
            .padding(.bottom, DS.Spacing.xl)
        }
        .padding(.horizontal, DS.Spacing.lg)
    }

    private func permissionRow(symbol: String, title: String, caption: String) -> some View {
        HStack(spacing: DS.Spacing.sm) {
            Image(systemName: symbol)
                .font(.system(size: 18))
                .foregroundStyle(DS.Palette.fblaGold)
                .frame(width: 36)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(DS.Typo.subBody.weight(.semibold))
                    .foregroundStyle(DS.Palette.textPrimary)
                Text(caption)
                    .font(DS.Typo.caption)
                    .foregroundStyle(DS.Palette.textSecondary)
            }
            Spacer()
        }
        .padding(DS.Spacing.sm)
        .glassChrome(cornerRadius: DS.Radius.md)
    }
}

private func header(title: String, subtitle: String) -> some View {
    VStack(alignment: .leading, spacing: 6) {
        Text(title)
            .font(DS.Typo.display)
            .foregroundStyle(DS.Palette.textPrimary)
            .accessibilityAddTraits(.isHeader)
        Text(subtitle)
            .font(DS.Typo.subBody)
            .foregroundStyle(DS.Palette.textSecondary)
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .padding(.top, DS.Spacing.lg)
}
