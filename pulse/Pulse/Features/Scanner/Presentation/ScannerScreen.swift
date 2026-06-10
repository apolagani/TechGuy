import SwiftUI
import SwiftData
import VisionKit
import Vision
import PhotosUI
import Observation

@MainActor
@Observable
final class ScannerViewModel {
    enum Stage {
        case capture, review
    }

    var stage: Stage = .capture
    private(set) var liveLines: [String] = []
    var draft = ContactDraft()
    var nameText = ""
    var emailText = ""
    var phoneText = ""
    var orgText = ""

    private unowned let app: AppModel

    init(app: AppModel) {
        self.app = app
    }

    var liveScannerAvailable: Bool {
        DataScannerViewController.isSupported && DataScannerViewController.isAvailable
    }

    func updateLiveLines(_ lines: [String]) {
        liveLines = lines
    }

    func useLines(_ lines: [String]) {
        draft = BusinessCardParser.parse(lines: lines)
        nameText = draft.name ?? ""
        emailText = draft.email ?? ""
        phoneText = draft.phone ?? ""
        orgText = draft.organization ?? draft.title ?? ""
        stage = .review
        Haptics.success()
    }

    func ocr(imageData: Data) async {
        guard let uiImage = UIImage(data: imageData), let cgImage = uiImage.cgImage else {
            app.toasts.show("Couldn't read that image.", style: .error)
            return
        }
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = true
        let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
        let lines: [String] = await Task.detached(priority: .userInitiated) {
            try? handler.perform([request])
            let observations = request.results ?? []
            return observations.compactMap { $0.topCandidates(1).first?.string }
        }.value
        guard !lines.isEmpty else {
            app.toasts.show("No text found — try a sharper photo.", style: .error)
            return
        }
        useLines(lines)
    }

    /// Simulator/demo path: a believable card without any camera.
    func useSampleCard() {
        useLines([
            "Jordan Velez",
            "Chapter President",
            "Bayline High School FBLA",
            "jordan.velez@students.bayline.k12.ca.us",
            "(702) 555-0188",
        ])
    }

    // Validation on the editable draft (PRD §8: validate all user input,
    // even when a camera typed it).
    var nameError: String? { nameText.isEmpty ? "Add a name so you remember who this is." : Validate.personName(nameText) }
    var emailError: String? { emailText.isEmpty ? nil : Validate.email(emailText) }
    var phoneError: String? { phoneText.isEmpty ? nil : Validate.phone(phoneText) }
    var canSave: Bool { nameError == nil && emailError == nil && phoneError == nil }

    func save() -> Bool {
        guard canSave else { return false }
        let detailParts = [orgText, emailText, Validate.e164(phoneText) ?? phoneText]
            .filter { !$0.isEmpty }
        app.context.insert(PersistedConnection(
            memberId: nil,
            displayName: nameText.trimmingCharacters(in: .whitespaces),
            detail: detailParts.joined(separator: " · "),
            kindRaw: "scanned",
            statusRaw: "connected"
        ))
        try? app.context.save()
        app.toasts.show("\(nameText) added to your network", style: .success)
        app.evaluateCountBadges()
        return true
    }
}

/// Business-card scanner (PRD §6.6): live VisionKit scanning on device,
/// Vision OCR on a photo, or a sample card — all landing in the same
/// editable, validated draft.
struct ScannerScreen: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    @State private var vm: ScannerViewModel?
    @State private var photoItem: PhotosPickerItem?

    var body: some View {
        NavigationStack {
            ZStack {
                DS.backgroundGradient.ignoresSafeArea()
                if let vm {
                    switch vm.stage {
                    case .capture: capture(vm)
                    case .review: review(vm)
                    }
                }
            }
            .navigationTitle("Card Scanner")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
        }
        .onAppear {
            if vm == nil { vm = ScannerViewModel(app: app) }
        }
        .onChange(of: photoItem) {
            guard let photoItem else { return }
            Task {
                if let data = try? await photoItem.loadTransferable(type: Data.self) {
                    await vm?.ocr(imageData: data)
                }
            }
        }
    }

    @ViewBuilder
    private func capture(_ vm: ScannerViewModel) -> some View {
        VStack(spacing: DS.Spacing.md) {
            if vm.liveScannerAvailable {
                LiveCardScanner { lines in
                    vm.updateLiveLines(lines)
                }
                .clipShape(RoundedRectangle(cornerRadius: DS.Radius.lg, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: DS.Radius.lg, style: .continuous)
                        .strokeBorder(DS.Palette.glassEdge, lineWidth: 1)
                )
                .padding(.horizontal, DS.Spacing.md)
                .accessibilityLabel("Camera viewfinder, point at a business card")

                Button {
                    vm.useLines(vm.liveLines)
                } label: {
                    Label("Capture \(vm.liveLines.count) lines", systemImage: "text.viewfinder")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(PulseButtonStyle(kind: .primary, fullWidth: true))
                .disabled(vm.liveLines.isEmpty)
                .padding(.horizontal, DS.Spacing.md)
            } else {
                EmptyStateView(
                    symbol: "camera.viewfinder",
                    message: "Live scanning needs a real device camera — use a photo or the sample card."
                )
            }

            HStack(spacing: DS.Spacing.xs) {
                PhotosPicker(selection: $photoItem, matching: .images) {
                    Label("Scan a photo", systemImage: "photo")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(PulseButtonStyle(kind: .glass, fullWidth: true))
                Button {
                    vm.useSampleCard()
                } label: {
                    Label("Sample card", systemImage: "rectangle.dashed")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(PulseButtonStyle(kind: .glass, fullWidth: true))
            }
            .padding(.horizontal, DS.Spacing.md)
            Text("OCR runs entirely on this device.")
                .font(DS.Typo.micro)
                .foregroundStyle(DS.Palette.textTertiary)
                .padding(.bottom, DS.Spacing.md)
        }
        .padding(.top, DS.Spacing.sm)
    }

    private func review(_ vm: ScannerViewModel) -> some View {
        @Bindable var vm = vm
        return ScrollView {
            VStack(alignment: .leading, spacing: DS.Spacing.md) {
                Label("Check what the scanner read", systemImage: "wand.and.stars")
                    .font(DS.Typo.subBody.weight(.semibold))
                    .foregroundStyle(DS.Palette.accentCyan)
                ValidatedField(label: "Name", text: $vm.nameText, error: vm.nameError, contentType: .name)
                ValidatedField(label: "Organization", text: $vm.orgText, placeholder: "Chapter, school, or company")
                ValidatedField(label: "Email", text: $vm.emailText, error: vm.emailError,
                               keyboard: .emailAddress, capitalization: .never)
                ValidatedField(label: "Phone", text: $vm.phoneText, error: vm.phoneError, keyboard: .phonePad)

                HStack(spacing: DS.Spacing.xs) {
                    Button("Rescan") {
                        vm.stage = .capture
                    }
                    .buttonStyle(PulseButtonStyle(kind: .glass, fullWidth: true))
                    Button("Save to network") {
                        if vm.save() {
                            Haptics.success()
                            dismiss()
                        }
                    }
                    .buttonStyle(PulseButtonStyle(kind: .primary, fullWidth: true))
                    .disabled(!vm.canSave)
                }
            }
            .padding(DS.Spacing.md)
        }
        .scrollDismissesKeyboard(.interactively)
        .scrollIndicators(.hidden)
    }
}

/// VisionKit live text scanner. Accumulates all currently recognized text
/// items; the parent decides when to "capture" them into a draft.
struct LiveCardScanner: UIViewControllerRepresentable {
    var onLinesChanged: ([String]) -> Void

    func makeUIViewController(context: Context) -> DataScannerViewController {
        let scanner = DataScannerViewController(
            recognizedDataTypes: [.text()],
            qualityLevel: .balanced,
            recognizesMultipleItems: true,
            isHighlightingEnabled: true
        )
        scanner.delegate = context.coordinator
        // startScanning must run after the controller is on screen.
        DispatchQueue.main.async {
            try? scanner.startScanning()
        }
        return scanner
    }

    func updateUIViewController(_ controller: DataScannerViewController, context: Context) {
        context.coordinator.onLinesChanged = onLinesChanged
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(onLinesChanged: onLinesChanged)
    }

    final class Coordinator: NSObject, DataScannerViewControllerDelegate {
        var onLinesChanged: ([String]) -> Void

        init(onLinesChanged: @escaping ([String]) -> Void) {
            self.onLinesChanged = onLinesChanged
        }

        private func publish(_ allItems: [RecognizedItem]) {
            let lines = allItems.compactMap { item -> String? in
                if case .text(let text) = item { return text.transcript }
                return nil
            }
            onLinesChanged(lines)
        }

        func dataScanner(_ dataScanner: DataScannerViewController, didAdd addedItems: [RecognizedItem], allItems: [RecognizedItem]) {
            publish(allItems)
        }

        func dataScanner(_ dataScanner: DataScannerViewController, didUpdate updatedItems: [RecognizedItem], allItems: [RecognizedItem]) {
            publish(allItems)
        }

        func dataScanner(_ dataScanner: DataScannerViewController, didRemove removedItems: [RecognizedItem], allItems: [RecognizedItem]) {
            publish(allItems)
        }
    }
}
