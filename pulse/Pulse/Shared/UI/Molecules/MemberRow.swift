import SwiftUI

enum ConnectionDisplayState {
    case none, requested, connected
}

struct MemberRow: View {
    var member: Member
    var chapterName: String?
    var connection: ConnectionDisplayState = .none
    var onConnect: (() -> Void)? = nil

    var body: some View {
        HStack(spacing: DS.Spacing.sm) {
            AvatarView(name: member.name, seed: member.avatarSeed, size: 46)
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 5) {
                    Text(member.name)
                        .font(DS.Typo.body.weight(.semibold))
                        .foregroundStyle(DS.Palette.textPrimary)
                    if let pronouns = member.pronouns {
                        Text(pronouns)
                            .font(DS.Typo.micro)
                            .foregroundStyle(DS.Palette.textTertiary)
                    }
                }
                Text(subtitle)
                    .font(DS.Typo.caption)
                    .foregroundStyle(DS.Palette.textSecondary)
                    .lineLimit(1)
                if member.privacy.showSkills && !member.skills.isEmpty {
                    HStack(spacing: 4) {
                        ForEach(member.skills.prefix(2), id: \.self) { skill in
                            Chip(text: skill, tint: DS.Palette.fblaBlueLight)
                        }
                        if member.skills.count > 2 {
                            Text("+\(member.skills.count - 2)")
                                .font(DS.Typo.micro)
                                .foregroundStyle(DS.Palette.textTertiary)
                        }
                    }
                }
            }
            Spacer()
            if let onConnect {
                connectButton(action: onConnect)
            }
        }
        .padding(.vertical, 6)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(member.name), \(subtitle)")
    }

    private var subtitle: String {
        var parts: [String] = []
        if let chapterName { parts.append(chapterName) }
        if member.privacy.showGrade { parts.append(member.grade.label) }
        parts.append(member.state)
        return parts.joined(separator: " · ")
    }

    @ViewBuilder
    private func connectButton(action: @escaping () -> Void) -> some View {
        switch connection {
        case .none:
            Button(action: action) {
                Image(systemName: "person.badge.plus")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(DS.Palette.fblaBlueLight)
                    .padding(9)
                    .background(DS.Palette.fblaBlueLight.opacity(0.14), in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Request connection with \(member.name)")
        case .requested:
            Image(systemName: "hourglass")
                .font(.system(size: 15))
                .foregroundStyle(DS.Palette.fblaGold)
                .accessibilityLabel("Connection requested")
        case .connected:
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 17))
                .foregroundStyle(DS.Palette.success)
                .accessibilityLabel("Connected")
        }
    }
}
