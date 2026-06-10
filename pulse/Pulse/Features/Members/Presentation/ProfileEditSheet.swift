import SwiftUI
import SwiftData
import PhotosUI
import Observation

/// Edit-profile form: every field runs both validation levels live
/// (PRD §5.1 / §8) and Save stays disabled until the form is clean.
@MainActor
@Observable
final class ProfileEditModel {
    var name = ""
    var pronouns = ""
    var email = ""
    var bio = ""
    var grade: GradeLevel = .junior
    var chapterId = ""
    var birthdate = Calendar.current.date(byAdding: .year, value: -16, to: .now) ?? .now
    var skills: Set<String> = []
    var lookingFor: Set<LookingFor> = []
    var mentorInterest: MentorInterest = .none
    var avatarData: Data?
    var showEmail = false
    var showGrade = true
    var showHistory = true
    var showSkills = true
    var discoverableOnRadar = true
    private(set) var chapters: [Chapter] = []

    private unowned let app: AppModel

    init(app: AppModel) {
        self.app = app
        if let profile = try? app.context.fetch(FetchDescriptor<PersistedProfile>()).first {
            name = profile.name
            pronouns = profile.pronouns ?? ""
            email = profile.email
            bio = profile.bio
            grade = GradeLevel(rawValue: profile.gradeRaw) ?? .junior
            chapterId = profile.chapterId
            birthdate = profile.birthdate
            skills = Set(profile.skills)
            lookingFor = Set(profile.lookingForRaw.compactMap(LookingFor.init(rawValue:)))
            mentorInterest = MentorInterest(rawValue: profile.mentorInterestRaw) ?? .none
            avatarData = profile.avatarData
            showEmail = profile.showEmail
            showGrade = profile.showGrade
            showHistory = profile.showHistory
            showSkills = profile.showSkills
            discoverableOnRadar = profile.discoverableOnRadar
        }
    }

    func loadChapters() async {
        chapters = ((try? await app.repos.members.chapters()) ?? [])
            .filter { $0.id != World.hqChapterId }
    }

    // Validation: syntactic first, then semantic (PRD §8 ordering).
    var nameError: String? { Validate.personName(name) }
    var emailError: String? {
        Validate.email(email) ?? Semantic.schoolEmail(email, chapters: chapters)
    }
    var chapterError: String? {
        Semantic.chapterMatchesEmail(chapterId: chapterId, email: email, chapters: chapters)
    }
    var bioError: String? { Validate.bio(bio) ?? Semantic.bioPrivacy(bio) }
    var birthdateError: String? { Semantic.birthdate(birthdate) }

    var canSave: Bool {
        nameError == nil && emailError == nil && chapterError == nil
            && bioError == nil && birthdateError == nil && !chapterId.isEmpty
    }

    func save() -> Bool {
        guard canSave,
              let profile = try? app.context.fetch(FetchDescriptor<PersistedProfile>()).first
        else { return false }
        profile.name = name.trimmingCharacters(in: .whitespaces)
        profile.pronouns = pronouns.isEmpty ? nil : pronouns
        profile.email = email.trimmingCharacters(in: .whitespaces).lowercased()
        profile.bio = bio
        profile.gradeRaw = grade.rawValue
        profile.chapterId = chapterId
        profile.state = chapters.first { $0.id == chapterId }?.state ?? profile.state
        profile.birthdate = birthdate
        profile.skills = Array(skills).sorted()
        profile.lookingForRaw = lookingFor.map(\.rawValue).sorted()
        profile.mentorInterestRaw = mentorInterest.rawValue
        profile.avatarData = avatarData
        profile.showEmail = showEmail
        profile.showGrade = showGrade
        profile.showHistory = showHistory
        profile.showSkills = showSkills
        profile.discoverableOnRadar = discoverableOnRadar
        try? app.context.save()
        app.refreshUserFromStore()
        return true
    }

    /// PRD §5.1 wants avatars normalized to 512×512. iOS has no system WebP
    /// encoder, so we store 512×512 JPEG (q 0.85) — same goal, first-party API.
    func processPickedImage(_ data: Data) {
        guard let image = UIImage(data: data) else { return }
        let side: CGFloat = 512
        let scale = max(side / image.size.width, side / image.size.height)
        let scaled = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: side, height: side))
        let result = renderer.image { _ in
            image.draw(in: CGRect(
                x: (side - scaled.width) / 2,
                y: (side - scaled.height) / 2,
                width: scaled.width,
                height: scaled.height
            ))
        }
        avatarData = result.jpegData(compressionQuality: 0.85)
    }
}

struct ProfileEditSheet: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    @State private var vm: ProfileEditModel?
    @State private var photoItem: PhotosPickerItem?

    var body: some View {
        NavigationStack {
            ZStack {
                DS.backgroundGradient.ignoresSafeArea()
                if let vm {
                    form(vm)
                }
            }
            .navigationTitle("Edit profile")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        if vm?.save() == true {
                            Haptics.success()
                            app.toasts.show("Profile updated", style: .success)
                            dismiss()
                        }
                    }
                    .disabled(!(vm?.canSave ?? false))
                    .fontWeight(.bold)
                }
            }
        }
        .onAppear {
            if vm == nil { vm = ProfileEditModel(app: app) }
        }
        .task { await vm?.loadChapters() }
        .onChange(of: photoItem) {
            guard let photoItem else { return }
            Task {
                if let data = try? await photoItem.loadTransferable(type: Data.self) {
                    vm?.processPickedImage(data)
                }
            }
        }
    }

    @ViewBuilder
    private func form(_ vm: ProfileEditModel) -> some View {
        @Bindable var vm = vm
        ScrollView {
            VStack(alignment: .leading, spacing: DS.Spacing.md) {
                HStack {
                    Spacer()
                    PhotosPicker(selection: $photoItem, matching: .images) {
                        ZStack(alignment: .bottomTrailing) {
                            AvatarView(
                                name: vm.name.isEmpty ? "Me" : vm.name,
                                seed: 0x50_55_4C_53,
                                size: 92,
                                imageData: vm.avatarData
                            )
                            Image(systemName: "camera.fill")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundStyle(.white)
                                .padding(7)
                                .background(DS.brandGradient, in: Circle())
                        }
                    }
                    .accessibilityLabel("Change profile photo")
                    Spacer()
                }

                ValidatedField(label: "Full name", text: $vm.name,
                               placeholder: "Ava Tran", error: vm.nameError,
                               contentType: .name)
                ValidatedField(label: "Pronouns (optional)", text: $vm.pronouns,
                               placeholder: "she/her", capitalization: .never)
                ValidatedField(label: "School email", text: $vm.email,
                               placeholder: "you@school.k12.nv.us", error: vm.emailError,
                               keyboard: .emailAddress, contentType: .emailAddress,
                               capitalization: .never)

                chapterPicker(vm)
                gradeAndBirthdate(vm)

                ValidatedField(label: "Bio", text: $vm.bio,
                               placeholder: "What are you building this year?",
                               error: vm.bioError, axis: .vertical)

                skillsSection(vm)
                mentorSection(vm)
                privacySection(vm)
            }
            .padding(DS.Spacing.md)
            .padding(.bottom, DS.Spacing.xxl)
        }
        .scrollIndicators(.hidden)
        .scrollDismissesKeyboard(.interactively)
    }

    private func chapterPicker(_ vm: ProfileEditModel) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Chapter")
                .font(DS.Typo.caption)
                .foregroundStyle(DS.Palette.textSecondary)
            Menu {
                ForEach(vm.chapters) { chapter in
                    Button("\(chapter.name) — \(chapter.school)") {
                        vm.chapterId = chapter.id
                    }
                }
            } label: {
                HStack {
                    Text(vm.chapters.first { $0.id == vm.chapterId }?.name ?? "Choose your chapter")
                        .font(DS.Typo.body)
                        .foregroundStyle(vm.chapterId.isEmpty ? DS.Palette.textTertiary : DS.Palette.textPrimary)
                    Spacer()
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.system(size: 12))
                        .foregroundStyle(DS.Palette.textTertiary)
                }
                .padding(.horizontal, DS.Spacing.md)
                .padding(.vertical, 12)
                .background(DS.Palette.glassWhite, in: RoundedRectangle(cornerRadius: DS.Radius.md, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: DS.Radius.md, style: .continuous)
                        .strokeBorder(vm.chapterError == nil ? DS.Palette.glassEdge : DS.Palette.danger.opacity(0.8), lineWidth: 1.2)
                )
            }
            .accessibilityLabel("Chapter picker")
            if let error = vm.chapterError {
                Label(error, systemImage: "exclamationmark.circle.fill")
                    .font(DS.Typo.caption)
                    .foregroundStyle(DS.Palette.danger)
            }
        }
    }

    private func gradeAndBirthdate(_ vm: ProfileEditModel) -> some View {
        @Bindable var vm = vm
        return VStack(alignment: .leading, spacing: DS.Spacing.sm) {
            VStack(alignment: .leading, spacing: 6) {
                Text("Grade")
                    .font(DS.Typo.caption)
                    .foregroundStyle(DS.Palette.textSecondary)
                Picker("Grade", selection: $vm.grade) {
                    ForEach(GradeLevel.allCases) { grade in
                        Text(grade.label).tag(grade)
                    }
                }
                .pickerStyle(.segmented)
            }
            VStack(alignment: .leading, spacing: 6) {
                DatePicker("Birthdate", selection: $vm.birthdate, displayedComponents: .date)
                    .font(DS.Typo.body)
                    .foregroundStyle(DS.Palette.textPrimary)
                    .tint(DS.Palette.fblaBlueLight)
                if let error = vm.birthdateError {
                    Label(error, systemImage: "exclamationmark.circle.fill")
                        .font(DS.Typo.caption)
                        .foregroundStyle(DS.Palette.danger)
                }
            }
        }
    }

    private func skillsSection(_ vm: ProfileEditModel) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Skills")
                .font(DS.Typo.caption)
                .foregroundStyle(DS.Palette.textSecondary)
            FlowLayout(spacing: 6) {
                ForEach(SeedFactory.skillsPool, id: \.self) { skill in
                    let isOn = vm.skills.contains(skill)
                    Button {
                        Haptics.selection()
                        if isOn { vm.skills.remove(skill) } else { vm.skills.insert(skill) }
                    } label: {
                        Chip(text: skill, tint: DS.Palette.fblaBlueLight, filled: isOn)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(skill)
                    .accessibilityAddTraits(isOn ? [.isSelected] : [])
                }
            }
        }
    }

    private func mentorSection(_ vm: ProfileEditModel) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Mentorship")
                .font(DS.Typo.caption)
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
            Text("Looking for")
                .font(DS.Typo.caption)
                .foregroundStyle(DS.Palette.textSecondary)
                .padding(.top, 6)
            FlowLayout(spacing: 6) {
                ForEach(LookingFor.allCases) { goal in
                    let isOn = vm.lookingFor.contains(goal)
                    Button {
                        Haptics.selection()
                        if isOn { vm.lookingFor.remove(goal) } else { vm.lookingFor.insert(goal) }
                    } label: {
                        Chip(text: goal.label, tint: DS.Palette.accentMagenta, filled: isOn)
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(isOn ? [.isSelected] : [])
                }
            }
        }
    }

    private func privacySection(_ vm: ProfileEditModel) -> some View {
        @Bindable var vm = vm
        return GlassCard(variant: .flat) {
            VStack(alignment: .leading, spacing: DS.Spacing.xs) {
                Text("PRIVACY — WHO SEES WHAT")
                    .font(DS.Typo.micro)
                    .foregroundStyle(DS.Palette.textSecondary)
                Toggle("Show email to connections", isOn: $vm.showEmail)
                Toggle("Show grade level", isOn: $vm.showGrade)
                Toggle("Show competitive history", isOn: $vm.showHistory)
                Toggle("Show skills", isOn: $vm.showSkills)
                Toggle("Discoverable on Networking Radar", isOn: $vm.discoverableOnRadar)
            }
            .font(DS.Typo.subBody)
            .foregroundStyle(DS.Palette.textPrimary)
            .tint(DS.Palette.fblaBlue)
        }
    }
}
