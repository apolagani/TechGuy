import SwiftUI
import SwiftData
import SceneKit
import Observation

@MainActor
@Observable
final class RadarViewModel {
    private(set) var nearby: [NearbyMember] = []
    private(set) var selected: NearbyMember?
    private(set) var isDiscoverable = true
    let scene = PulseScenes.radarScene()

    private var streamTask: Task<Void, Never>?
    private unowned let app: AppModel

    init(app: AppModel) {
        self.app = app
        isDiscoverable = app.currentUser?.privacy.discoverableOnRadar ?? true
    }

    func start() {
        guard isDiscoverable, streamTask == nil else { return }
        let provider = app.repos.proximity(app.currentUser?.id ?? "me", app.connectionIds())
        streamTask = Task { [weak self] in
            for await snapshot in provider.updates() {
                guard let self, !Task.isCancelled else { return }
                self.nearby = snapshot
                PulseScenes.updateRadar(scene: self.scene, members: snapshot)
                if let selected = self.selected {
                    self.selected = snapshot.first { $0.id == selected.id }
                }
            }
        }
    }

    func stop() {
        streamTask?.cancel()
        streamTask = nil
    }

    func select(id: String) {
        selected = nearby.first { $0.id == id }
        if selected != nil { Haptics.tap() }
    }

    func optInToRadar() {
        guard let profile = try? app.context.fetch(FetchDescriptor<PersistedProfile>()).first else { return }
        profile.discoverableOnRadar = true
        try? app.context.save()
        app.refreshUserFromStore()
        isDiscoverable = true
        start()
    }

    func connect(_ member: Member) {
        app.context.insert(PersistedConnection(
            memberId: member.id,
            displayName: member.name,
            detail: nil,
            kindRaw: "member",
            statusRaw: "requested"
        ))
        try? app.context.save()
        Haptics.success()
        app.toasts.show("Connection request sent to \(member.name)", style: .success)
        app.evaluateCountBadges()
        if let index = nearby.firstIndex(where: { $0.id == member.id }) {
            nearby[index].isConnection = true
            PulseScenes.updateRadar(scene: scene, members: nearby)
        }
    }

    func isConnected(_ id: String) -> Bool {
        app.connectionIds().contains(id)
    }
}

/// Conference-floor proximity view (PRD §6.2): you at the center, nearby
/// members orbiting on distance rings. 3D SceneKit normally; a fully
/// interactive 2D Canvas under Reduce Motion / reduce-effects.
struct RadarScreen: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var vm: RadarViewModel?

    var body: some View {
        ZStack {
            DS.backgroundGradient.ignoresSafeArea()
            if let vm {
                content(vm)
            }
        }
        .onAppear {
            if vm == nil { vm = RadarViewModel(app: app) }
            vm?.start()
        }
        .onDisappear { vm?.stop() }
    }

    @ViewBuilder
    private func content(_ vm: RadarViewModel) -> some View {
        VStack(spacing: 0) {
            header
            if !vm.isDiscoverable {
                privacyOff(vm)
            } else {
                ZStack {
                    if reduceMotion || app.settings.reduceEffects {
                        Radar2DView(nearby: vm.nearby) { vm.select(id: $0) }
                    } else {
                        SceneKitView(
                            scene: vm.scene,
                            allowsCameraControl: true,
                            onTapNode: { name in
                                guard name.hasPrefix("m|") else { return }
                                vm.select(id: String(name.dropFirst(2)))
                            }
                        )
                        .accessibilityLabel("3D radar showing \(vm.nearby.count) nearby members. Pinch to zoom, tap an orb to select.")
                    }
                }
                .frame(maxHeight: .infinity)
                bottomPanel(vm)
            }
        }
    }

    private var header: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text("Networking Radar")
                    .font(DS.Typo.title)
                    .foregroundStyle(DS.Palette.textPrimary)
                Text("Members near you at the conference · demo proximity feed")
                    .font(DS.Typo.micro)
                    .foregroundStyle(DS.Palette.textTertiary)
            }
            Spacer()
            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(DS.Palette.textSecondary)
                    .frame(width: 36, height: 36)
                    .background(DS.Palette.glassWhite, in: Circle())
            }
            .accessibilityLabel("Close radar")
        }
        .padding(DS.Spacing.md)
    }

    private func privacyOff(_ vm: RadarViewModel) -> some View {
        VStack {
            Spacer()
            EmptyStateView(
                symbol: "eye.slash",
                message: "Radar is two-way: to see nearby members, they need to see you.",
                ctaTitle: "Turn on discoverability",
                ctaAction: { vm.optInToRadar() }
            )
            Spacer()
        }
    }

    @ViewBuilder
    private func bottomPanel(_ vm: RadarViewModel) -> some View {
        VStack(spacing: DS.Spacing.xs) {
            if let selection = vm.selected {
                GlassCard(variant: .elevated) {
                    VStack(spacing: DS.Spacing.sm) {
                        MemberRow(member: selection.member, chapterName: nil)
                        HStack {
                            Label("\(Int(selection.distanceMeters)) m away", systemImage: "location.fill")
                                .font(DS.Typo.caption)
                                .foregroundStyle(DS.Palette.accentCyan)
                            Spacer()
                            if selection.isConnection || vm.isConnected(selection.id) {
                                Chip(text: "Connected", symbol: "checkmark", tint: DS.Palette.success)
                            } else {
                                Button("Connect") { vm.connect(selection.member) }
                                    .buttonStyle(.pulsePrimary)
                            }
                        }
                    }
                }
            } else {
                Text("Tap an orb to see who it is — gold rings are people you know.")
                    .font(DS.Typo.caption)
                    .foregroundStyle(DS.Palette.textSecondary)
                    .frame(maxWidth: .infinity)
                    .padding(DS.Spacing.sm)
                    .glassChrome(cornerRadius: DS.Radius.md)
            }
            Text("Privacy: radar only runs inside conference geofences and only shows opted-in members.")
                .font(DS.Typo.micro)
                .foregroundStyle(DS.Palette.textTertiary)
                .multilineTextAlignment(.center)
        }
        .padding(DS.Spacing.md)
    }
}

/// Accessible 2D fallback — same data, same interactions, zero 3D.
struct Radar2DView: View {
    var nearby: [NearbyMember]
    var onSelect: (String) -> Void

    var body: some View {
        GeometryReader { geo in
            let center = CGPoint(x: geo.size.width / 2, y: geo.size.height / 2)
            let maxRadius = min(geo.size.width, geo.size.height) * 0.44

            ZStack {
                ForEach([0.33, 0.66, 1.0], id: \.self) { fraction in
                    Circle()
                        .stroke(DS.Palette.accentCyan.opacity(fraction == 1.0 ? 0.15 : 0.3), lineWidth: 1)
                        .frame(width: maxRadius * 2 * fraction, height: maxRadius * 2 * fraction)
                        .position(center)
                }
                Circle()
                    .fill(DS.Palette.fblaGold)
                    .frame(width: 18, height: 18)
                    .position(center)
                    .accessibilityLabel("You are at the center")

                ForEach(nearby) { item in
                    let radius = 30 + (min(item.distanceMeters, 50) / 50) * (maxRadius - 40)
                    let x = center.x + Foundation.cos(item.bearing) * radius
                    let y = center.y + Foundation.sin(item.bearing) * radius
                    Button {
                        onSelect(item.id)
                    } label: {
                        AvatarView(name: item.member.name, seed: item.member.avatarSeed,
                                   size: 34, showRing: item.isConnection)
                    }
                    .buttonStyle(.plain)
                    .position(x: x, y: y)
                    .accessibilityLabel("\(item.member.name), \(Int(item.distanceMeters)) meters away\(item.isConnection ? ", connected" : "")")
                }
            }
            .animation(DS.Spring.soft, value: nearby)
        }
    }
}
