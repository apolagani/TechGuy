import SwiftUI

/// Feed post card: announcement, article (with TL;DR chip), or photo
/// carousel. Dumb component — owners pass callbacks (PRD §4.2: components
/// are dumb and reusable).
struct AnnouncementTile: View {
    var post: Announcement
    var author: Member?
    var chapterName: String?
    var hasReacted: Bool
    var viewerCanPin: Bool = false
    var onReact: () -> Void
    var onTogglePin: (() -> Void)? = nil

    var body: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: DS.Spacing.sm) {
                header
                if post.kind == .article, let title = post.title {
                    Text(title)
                        .font(DS.Typo.title)
                        .foregroundStyle(DS.Palette.textPrimary)
                }
                if let tldr = post.tldr {
                    TLDRChip(text: tldr)
                }
                Text(post.body)
                    .font(DS.Typo.body)
                    .foregroundStyle(post.kind == .photos ? DS.Palette.textSecondary : DS.Palette.textPrimary)
                    .lineSpacing(3)
                if post.kind == .photos && !post.photoSeeds.isEmpty {
                    PhotoCarousel(seeds: post.photoSeeds)
                }
                footer
            }
        }
        .contextMenu {
            if viewerCanPin, let onTogglePin {
                Button {
                    onTogglePin()
                } label: {
                    Label(post.pinned ? "Unpin from chapter feed" : "Pin to chapter feed",
                          systemImage: post.pinned ? "pin.slash" : "pin")
                }
            }
        }
    }

    private var header: some View {
        HStack(spacing: DS.Spacing.xs) {
            AvatarView(name: author?.name ?? "FBLA", seed: author?.avatarSeed ?? 0, size: 38)
            VStack(alignment: .leading, spacing: 1) {
                HStack(spacing: 5) {
                    Text(author?.name ?? "FBLA")
                        .font(DS.Typo.caption.weight(.semibold))
                        .foregroundStyle(DS.Palette.textPrimary)
                    if author?.role == .officer {
                        Image(systemName: "checkmark.seal.fill")
                            .font(.system(size: 10))
                            .foregroundStyle(DS.Palette.fblaGold)
                            .accessibilityLabel("Officer")
                    }
                }
                HStack(spacing: 4) {
                    if let chapterName {
                        Text(chapterName)
                    }
                    Text("·")
                    Text(Fmt.ago(post.createdAt))
                }
                .font(DS.Typo.micro)
                .foregroundStyle(DS.Palette.textTertiary)
            }
            Spacer()
            if post.pinned {
                Image(systemName: "pin.fill")
                    .font(.system(size: 12))
                    .foregroundStyle(DS.Palette.fblaGold)
                    .accessibilityLabel("Pinned post")
            }
            if let platform = post.sourcePlatform {
                Image(systemName: platform.symbol)
                    .font(.system(size: 14))
                    .foregroundStyle(DS.Palette.textTertiary)
                    .accessibilityLabel("From \(platform.label)")
            }
        }
    }

    private var footer: some View {
        HStack(spacing: DS.Spacing.lg) {
            Button(action: onReact) {
                HStack(spacing: 5) {
                    Image(systemName: hasReacted ? "heart.fill" : "heart")
                        .foregroundStyle(hasReacted ? DS.Palette.accentMagenta : DS.Palette.textSecondary)
                        .contentTransition(.symbolEffect(.replace))
                    Text("\(post.reactionCount)")
                        .font(DS.Typo.caption.monospacedDigit())
                        .foregroundStyle(DS.Palette.textSecondary)
                }
            }
            .buttonStyle(.plain)
            .accessibilityLabel(hasReacted ? "Remove reaction" : "React")
            .accessibilityValue("\(post.reactionCount) reactions")

            HStack(spacing: 5) {
                Image(systemName: "bubble.right")
                Text("\(post.comments.count)")
                    .font(DS.Typo.caption.monospacedDigit())
            }
            .foregroundStyle(DS.Palette.textSecondary)
            .accessibilityLabel("\(post.comments.count) comments")

            Spacer()

            ShareLink(item: shareText) {
                Image(systemName: "square.and.arrow.up")
                    .foregroundStyle(DS.Palette.textSecondary)
            }
            .accessibilityLabel("Share post")
        }
        .font(.system(size: 16))
    }

    private var shareText: String {
        let head = post.title ?? "FBLA update"
        return "\(head)\n\n\(post.body)\n\n— shared from Pulse, the FBLA member app"
    }
}

/// "AI" summary chip above long articles (PRD §5.4).
struct TLDRChip: View {
    var text: String
    @State private var expanded = true

    var body: some View {
        HStack(alignment: .top, spacing: 6) {
            Image(systemName: "sparkles")
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(DS.Palette.accentCyan)
                .padding(.top, 2)
            Text(text)
                .font(DS.Typo.caption)
                .foregroundStyle(DS.Palette.textPrimary.opacity(0.9))
                .lineLimit(expanded ? nil : 1)
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(DS.Palette.accentCyan.opacity(0.08), in: RoundedRectangle(cornerRadius: DS.Radius.sm, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: DS.Radius.sm, style: .continuous)
                .strokeBorder(DS.Palette.accentCyan.opacity(0.25), lineWidth: 1)
        )
        .onTapGesture { withAnimation(DS.Spring.standard) { expanded.toggle() } }
        .accessibilityLabel("Summary: \(text)")
    }
}

private struct PhotoCarousel: View {
    var seeds: [UInt64]

    var body: some View {
        TabView {
            ForEach(Array(seeds.enumerated()), id: \.offset) { _, seed in
                GeneratedArt(seed: seed)
                    .padding(.horizontal, 2)
            }
        }
        .tabViewStyle(.page(indexDisplayMode: seeds.count > 1 ? .automatic : .never))
        .frame(height: 190)
        .accessibilityLabel("Photo carousel, \(seeds.count) photos")
    }
}
