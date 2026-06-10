import SwiftUI

/// Embedded Instagram-style grid for the chapter handle (PRD §5.5 — the
/// Basic Display API is mocked; cards come from the seeded backend).
struct InstagramGridMock: View {
    var handle: String
    var posts: [Announcement]

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 6), count: 3)

    var body: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: DS.Spacing.sm) {
                HStack {
                    Image(systemName: SocialPlatform.instagram.symbol)
                        .foregroundStyle(DS.Palette.accentMagenta)
                    Text("@\(handle)")
                        .font(DS.Typo.body.weight(.semibold))
                        .foregroundStyle(DS.Palette.textPrimary)
                    Spacer()
                    Button("Open") {
                        SocialLinker.open(.instagram, handle: handle)
                    }
                    .buttonStyle(.pulseQuiet)
                    .accessibilityLabel("Open \(handle) on Instagram")
                }
                LazyVGrid(columns: columns, spacing: 6) {
                    ForEach(posts.prefix(6)) { post in
                        ZStack(alignment: .bottomLeading) {
                            GeneratedArt(seed: post.photoSeeds.first ?? 0, cornerRadius: DS.Radius.sm)
                                .aspectRatio(1, contentMode: .fit)
                            Label("\(post.reactionCount)", systemImage: "heart.fill")
                                .font(.system(size: 9, weight: .bold))
                                .foregroundStyle(.white)
                                .padding(5)
                        }
                        .accessibilityLabel("Instagram post, \(post.reactionCount) likes")
                    }
                }
            }
        }
    }
}

/// The @FBLA X timeline rendered as native cards (RSS-style pull, mocked).
struct XFeedCards: View {
    var handle: String
    var posts: [Announcement]

    var body: some View {
        VStack(spacing: DS.Spacing.sm) {
            HStack {
                Image(systemName: SocialPlatform.x.symbol)
                    .foregroundStyle(DS.Palette.textPrimary)
                Text("@\(handle)")
                    .font(DS.Typo.body.weight(.semibold))
                    .foregroundStyle(DS.Palette.textPrimary)
                Spacer()
                Button("Open") {
                    SocialLinker.open(.x, handle: handle)
                }
                .buttonStyle(.pulseQuiet)
                .accessibilityLabel("Open \(handle) on X")
            }
            .padding(.horizontal, DS.Spacing.xxs)

            ForEach(posts) { post in
                GlassCard(variant: .flat, cornerRadius: DS.Radius.md) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(post.body)
                            .font(DS.Typo.subBody)
                            .foregroundStyle(DS.Palette.textPrimary)
                            .lineSpacing(2)
                        HStack {
                            Text(Fmt.ago(post.createdAt))
                            Spacer()
                            Label("\(post.reactionCount)", systemImage: "heart")
                        }
                        .font(DS.Typo.micro)
                        .foregroundStyle(DS.Palette.textTertiary)
                    }
                }
            }
        }
    }
}

/// Deep-link row for a chapter's profiles on all four platforms.
struct SocialLinkRow: View {
    var handles: [SocialPlatform: String]

    var body: some View {
        HStack(spacing: DS.Spacing.sm) {
            ForEach(SocialPlatform.allCases) { platform in
                if let handle = handles[platform] {
                    Button {
                        Haptics.tap()
                        SocialLinker.open(platform, handle: handle)
                    } label: {
                        VStack(spacing: 4) {
                            Image(systemName: platform.symbol)
                                .font(.system(size: 21))
                                .foregroundStyle(DS.Palette.textPrimary)
                            Text(platform.label)
                                .font(DS.Typo.micro)
                                .foregroundStyle(DS.Palette.textTertiary)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, DS.Spacing.sm)
                        .background(DS.Palette.glassWhite, in: RoundedRectangle(cornerRadius: DS.Radius.md, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Open chapter \(platform.label)")
                }
            }
        }
    }
}
