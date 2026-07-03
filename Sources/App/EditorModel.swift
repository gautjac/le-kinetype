import SwiftUI
import Combine
import CoreGraphics
import AppKit
import UniformTypeIdentifiers

/// The observable editor state: the document, playback clock, and export status.
@MainActor
final class EditorModel: ObservableObject {
    @Published var document: KinetypeDocument {
        didSet { clampTime() }
    }

    // Playback
    @Published var currentTime: Double = 0
    @Published var isPlaying: Bool = false
    @Published var loops: Bool = true

    // Canvas design aids — preview-only, never baked into an export.
    /// A still frame from the footage, shown behind the title so Jac can design
    /// over the actual shot. Session state; not part of the document.
    @Published var referenceImage: NSImage? = nil
    @Published var referenceOpacity: Double = 0.6
    /// Broadcast title-safe / action-safe overlay.
    @Published var showSafeGuides: Bool = false

    // Export UI
    @Published var isExporting: Bool = false
    @Published var exportProgress: Double = 0
    @Published var lastExportMessage: String? = nil
    @Published var lastExportIsError: Bool = false

    private var timer: AnyCancellable?
    private var lastTick: CFTimeInterval = 0

    init(document: KinetypeDocument = KinetypeDocument()) {
        self.document = document
    }

    var clipDuration: Double { document.clipDuration }

    func clampTime() {
        currentTime = min(max(currentTime, 0), clipDuration)
    }

    // MARK: - Transport

    func togglePlay() { isPlaying ? pause() : play() }

    func play() {
        if currentTime >= clipDuration - 0.001 { currentTime = 0 }
        isPlaying = true
        lastTick = CACurrentMediaTime()
        timer = Timer.publish(every: 1.0 / 60.0, on: .main, in: .common)
            .autoconnect()
            .sink { [weak self] _ in self?.tick() }
    }

    func pause() {
        isPlaying = false
        timer?.cancel()
        timer = nil
    }

    func restart() {
        currentTime = 0
        if !isPlaying { objectWillChange.send() }
    }

    private func tick() {
        let now = CACurrentMediaTime()
        let dt = now - lastTick
        lastTick = now
        currentTime += dt
        if currentTime >= clipDuration {
            if loops {
                currentTime = currentTime.truncatingRemainder(dividingBy: max(clipDuration, 0.001))
            } else {
                currentTime = clipDuration
                pause()
            }
        }
    }

    // MARK: - Reference still

    /// Prompt for an image and load it as the canvas reference backdrop.
    func importReferenceImage() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.image]
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        if panel.runModal() == .OK, let url = panel.url {
            referenceImage = NSImage(contentsOf: url)
        }
    }

    func clearReferenceImage() { referenceImage = nil }

    // MARK: - Preset editing helpers

    /// Apply a preset from the library, preserving the rig reflow.
    func apply(preset: AnimationPreset) {
        pause()
        document.preset = preset
        clampTime()
    }

    // MARK: - Exports

    func exportMovie(to url: URL, pixelScale: CGFloat) {
        let doc = document
        runExport(label: "ProRes 4444") { [weak self] in
            try MovieExporter(document: doc, pixelScale: pixelScale)
                .export(to: url) { p in
                    Task { @MainActor in self?.exportProgress = p }
                }
            return "ProRes 4444 exporté : \(url.lastPathComponent)"
        }
    }

    func exportPNGSequence(to dir: URL, pixelScale: CGFloat) {
        let doc = document
        runExport(label: "PNG") { [weak self] in
            let n = try PNGSequenceExporter(document: doc, pixelScale: pixelScale)
                .export(to: dir) { p in
                    Task { @MainActor in self?.exportProgress = p }
                }
            return "\(n) images PNG exportées dans \(dir.lastPathComponent)/"
        }
    }

    func exportFCPXML(to url: URL) {
        let doc = document
        runExport(label: "FCPXML") {
            try FCPXMLExporter(document: doc).write(to: url)
            return "FCPXML exporté : \(url.lastPathComponent)"
        }
    }

    func installMotionTemplate(named name: String) {
        let doc = document
        runExport(label: "Motion") {
            let dir = try MotionTemplateExporter(document: doc, templateName: name)
                .install()
            return "Modèle Motion installé : \(dir.path)"
        }
    }

    private func runExport(label: String, _ work: @escaping @Sendable () throws -> String) {
        guard !isExporting else { return }
        isExporting = true
        exportProgress = 0
        lastExportMessage = nil
        lastExportIsError = false
        let wasPlaying = isPlaying
        pause()

        Task.detached(priority: .userInitiated) {
            do {
                let message = try work()
                await MainActor.run {
                    self.lastExportMessage = message
                    self.lastExportIsError = false
                    self.finishExport(resume: wasPlaying)
                }
            } catch {
                await MainActor.run {
                    self.lastExportMessage = "Échec \(label) : \(error.localizedDescription)"
                    self.lastExportIsError = true
                    self.finishExport(resume: false)
                }
            }
        }
    }

    private func finishExport(resume: Bool) {
        isExporting = false
        exportProgress = 0
        if resume { play() }
    }
}
