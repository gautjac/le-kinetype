import SwiftUI
import Combine
import CoreGraphics
import AppKit
import UniformTypeIdentifiers

/// The observable editor state: the project (many titles), the active title,
/// playback clock, undo history, and export status.
@MainActor
final class EditorModel: ObservableObject {
    // The project: an ordered list of named titles, one of them active.
    @Published private(set) var titles: [TitleDoc]
    @Published var activeTitleID: UUID {
        didSet { if oldValue != activeTitleID { clampTime(); scheduleSnapshot() } }
    }
    /// The current file on disk (set after Save/Open), for a plain ⌘S overwrite.
    @Published var projectURL: URL? = nil

    /// The active title's document. Editing bindings target this; writes fold
    /// back into `titles` so the whole project stays the single source of truth.
    var document: KinetypeDocument {
        get { titles.first(where: { $0.id == activeTitleID })?.document ?? KinetypeDocument() }
        set {
            guard let i = titles.firstIndex(where: { $0.id == activeTitleID }) else { return }
            titles[i].document = newValue
            clampTime()
            scheduleSnapshot()
        }
    }

    var activeTitle: TitleDoc? { titles.first(where: { $0.id == activeTitleID }) }

    // Playback
    @Published var currentTime: Double = 0
    @Published var isPlaying: Bool = false
    @Published var loops: Bool = true

    // Canvas design aids — preview-only, never baked into an export.
    @Published var referenceImage: NSImage? = nil
    @Published var referenceOpacity: Double = 0.6
    @Published var showSafeGuides: Bool = false

    // Export UI
    @Published var isExporting: Bool = false
    @Published var exportProgress: Double = 0
    @Published var lastExportMessage: String? = nil
    @Published var lastExportIsError: Bool = false

    private var timer: AnyCancellable?
    private var lastTick: CFTimeInterval = 0

    init(document: KinetypeDocument = KinetypeDocument()) {
        let first = TitleDoc(name: "Titre 1", document: document)
        self.titles = [first]
        self.activeTitleID = first.id
        self.undoBaseline = Snapshot(titles: [first], active: first.id)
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

    // MARK: - Titles

    /// Add a fresh title and make it active.
    func addTitle() {
        pause()
        let n = TitleDoc(name: "Titre \(titles.count + 1)", document: KinetypeDocument())
        titles.append(n)
        activeTitleID = n.id
    }

    /// Duplicate the active title (a common way to make a matching super).
    func duplicateActiveTitle() {
        guard let t = activeTitle else { return }
        pause()
        let copy = TitleDoc(name: t.name + " copie", document: t.document)
        if let i = titles.firstIndex(where: { $0.id == t.id }) {
            titles.insert(copy, at: i + 1)
        } else {
            titles.append(copy)
        }
        activeTitleID = copy.id
    }

    func deleteTitle(_ id: UUID) {
        guard titles.count > 1, let i = titles.firstIndex(where: { $0.id == id }) else { return }
        pause()
        titles.remove(at: i)
        if activeTitleID == id {
            activeTitleID = titles[min(i, titles.count - 1)].id
        } else {
            scheduleSnapshot()
        }
    }

    func selectTitle(_ id: UUID) {
        guard id != activeTitleID else { return }
        pause()
        activeTitleID = id
    }

    func renameActiveTitle(_ name: String) {
        guard let i = titles.firstIndex(where: { $0.id == activeTitleID }) else { return }
        titles[i].name = name
        scheduleSnapshot()
    }

    // MARK: - Undo / redo (coalesced project snapshots)

    private struct Snapshot: Equatable { var titles: [TitleDoc]; var active: UUID }
    private var undoStack: [Snapshot] = []
    private var redoStack: [Snapshot] = []
    private var undoBaseline: Snapshot
    private var pendingSnapshot: DispatchWorkItem?
    private var isTimeTravel = false

    var canUndo: Bool { !undoStack.isEmpty || currentSnapshot() != undoBaseline }
    var canRedo: Bool { !redoStack.isEmpty }

    private func currentSnapshot() -> Snapshot { Snapshot(titles: titles, active: activeTitleID) }

    /// Debounce edits into one undo step, so a slider drag is a single undo.
    private func scheduleSnapshot() {
        guard !isTimeTravel else { return }
        pendingSnapshot?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.commitSnapshot() }
        pendingSnapshot = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5, execute: work)
    }

    private func commitSnapshot() {
        pendingSnapshot = nil
        let cur = currentSnapshot()
        guard cur != undoBaseline else { return }
        undoStack.append(undoBaseline)
        if undoStack.count > 100 { undoStack.removeFirst() }
        redoStack.removeAll()
        undoBaseline = cur
        objectWillChange.send()
    }

    func undo() {
        pendingSnapshot?.cancel(); pendingSnapshot = nil
        commitSnapshot()                         // capture the in-flight edit first
        guard let prev = undoStack.popLast() else { return }
        redoStack.append(currentSnapshot())
        apply(snapshot: prev)
    }

    func redo() {
        guard let next = redoStack.popLast() else { return }
        undoStack.append(currentSnapshot())
        apply(snapshot: next)
    }

    private func apply(snapshot: Snapshot) {
        pause()
        isTimeTravel = true
        titles = snapshot.titles
        activeTitleID = snapshot.titles.contains(where: { $0.id == snapshot.active })
            ? snapshot.active : (snapshot.titles.first?.id ?? snapshot.active)
        undoBaseline = snapshot
        clampTime()
        isTimeTravel = false
    }

    // MARK: - Preset editing helpers

    /// Apply a preset from the library, preserving the rig reflow.
    func apply(preset: AnimationPreset) {
        pause()
        document.preset = preset
        clampTime()
    }

    // MARK: - Reference still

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

    // MARK: - Project save / open

    private static let projectType = UTType(filenameExtension: "kinetype") ?? .json

    /// Save to the current file, or prompt when there is none.
    func saveProject() {
        if let url = projectURL { writeProject(to: url) } else { saveProjectAs() }
    }

    func saveProjectAs() {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [Self.projectType]
        panel.nameFieldStringValue = "Projet.kinetype"
        if panel.runModal() == .OK, let url = panel.url { writeProject(to: url) }
    }

    private func writeProject(to url: URL) {
        do {
            let project = TitleProject(titles: titles)
            try project.encoded().write(to: url, options: .atomic)
            projectURL = url
            lastExportMessage = "Projet enregistré : \(url.lastPathComponent)"
            lastExportIsError = false
        } catch {
            lastExportMessage = "Échec de l'enregistrement : \(error.localizedDescription)"
            lastExportIsError = true
        }
    }

    func openProject() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [Self.projectType, .json]
        panel.canChooseDirectories = false
        if panel.runModal() == .OK, let url = panel.url {
            do {
                let project = try TitleProject.decoded(from: Data(contentsOf: url))
                loadProject(project, url: url)
            } catch {
                lastExportMessage = "Échec de l'ouverture : \(error.localizedDescription)"
                lastExportIsError = true
            }
        }
    }

    func newProject() {
        pause()
        loadProject(.starter, url: nil)
    }

    private func loadProject(_ project: TitleProject, url: URL?) {
        let titles = project.titles.isEmpty ? TitleProject.starter.titles : project.titles
        isTimeTravel = true
        self.titles = titles
        self.activeTitleID = titles[0].id
        self.projectURL = url
        undoStack.removeAll(); redoStack.removeAll()
        undoBaseline = Snapshot(titles: titles, active: titles[0].id)
        currentTime = 0
        isTimeTravel = false
        if url != nil { lastExportMessage = "Projet ouvert : \(url!.lastPathComponent)" }
        lastExportIsError = false
    }

    // MARK: - Single-title exports

    func exportMovie(to url: URL, pixelScale: CGFloat) {
        let doc = document
        runExport(label: "ProRes 4444") { [weak self] in
            try MovieExporter(document: doc, pixelScale: pixelScale)
                .export(to: url) { p in Task { @MainActor in self?.exportProgress = p } }
            return "ProRes 4444 exporté : \(url.lastPathComponent)"
        }
    }

    func exportPNGSequence(to dir: URL, pixelScale: CGFloat) {
        let doc = document
        runExport(label: "PNG") { [weak self] in
            let n = try PNGSequenceExporter(document: doc, pixelScale: pixelScale)
                .export(to: dir) { p in Task { @MainActor in self?.exportProgress = p } }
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

    func exportGlyphFCPXML(to url: URL) {
        let doc = document
        runExport(label: "FCPXML par glyphe") {
            try GlyphFCPXMLExporter(document: doc).write(to: url)
            return "FCPXML par glyphe exporté (\(doc.elementCount) titres) : \(url.lastPathComponent)"
        }
    }

    func installMotionTemplate(named name: String) {
        let doc = document
        runExport(label: "Motion") {
            let dir = try MotionTemplateExporter(document: doc, templateName: name).install()
            return "Modèle Motion installé : \(dir.path)"
        }
    }

    // MARK: - Batch export (every title in the project)

    /// Export every title to `dir`, one ProRes 4444 (alpha) each.
    func exportAllMovies(to dir: URL, pixelScale: CGFloat) {
        let items = titles
        runExport(label: "ProRes (lot)") { [weak self] in
            let fm = FileManager.default
            try fm.createDirectory(at: dir, withIntermediateDirectories: true)
            for (idx, t) in items.enumerated() {
                let url = dir.appendingPathComponent(Self.safeName(t.name, index: idx) + ".mov")
                try MovieExporter(document: t.document, pixelScale: pixelScale).export(to: url) { p in
                    let overall = (Double(idx) + p) / Double(items.count)
                    Task { @MainActor in self?.exportProgress = overall }
                }
            }
            return "\(items.count) titres exportés (ProRes) dans \(dir.lastPathComponent)/"
        }
    }

    /// Export every title to `dir`, one FCPXML each.
    func exportAllFCPXML(to dir: URL) {
        let items = titles
        runExport(label: "FCPXML (lot)") { [weak self] in
            let fm = FileManager.default
            try fm.createDirectory(at: dir, withIntermediateDirectories: true)
            for (idx, t) in items.enumerated() {
                let url = dir.appendingPathComponent(Self.safeName(t.name, index: idx) + ".fcpxml")
                try FCPXMLExporter(document: t.document).write(to: url)
                Task { @MainActor in self?.exportProgress = Double(idx + 1) / Double(items.count) }
            }
            return "\(items.count) titres exportés (FCPXML) dans \(dir.lastPathComponent)/"
        }
    }

    /// A filesystem-safe base name for a title.
    nonisolated static func safeName(_ name: String, index: Int) -> String {
        let cleaned = name
            .components(separatedBy: CharacterSet(charactersIn: "/\\:?%*|\"<>"))
            .joined(separator: "-")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let base = cleaned.isEmpty ? "Titre" : cleaned
        return String(format: "%02d_%@", index + 1, String(base.prefix(40)))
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
