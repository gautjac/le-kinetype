import Foundation

/// Persists Jac's custom animation presets as Codable JSON in Application
/// Support, alongside the built-in library that ships with the app.
@MainActor
public final class PresetStore: ObservableObject {
    @Published public private(set) var userPresets: [AnimationPreset] = []

    private let fileURL: URL

    public init() {
        let fm = FileManager.default
        let base = (try? fm.url(for: .applicationSupportDirectory,
                                in: .userDomainMask,
                                appropriateFor: nil, create: true))
            ?? fm.temporaryDirectory
        let dir = base.appendingPathComponent("LeKinetype", isDirectory: true)
        try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
        self.fileURL = dir.appendingPathComponent("presets.json")
        load()
    }

    /// Built-ins first, then the user's saved presets.
    public var allPresets: [AnimationPreset] {
        AnimationPreset.builtIns + userPresets
    }

    public func save(_ preset: AnimationPreset) {
        var p = preset
        if let idx = userPresets.firstIndex(where: { $0.id == p.id }) {
            userPresets[idx] = p
        } else {
            // Give a fresh identity so a "Save as" doesn't collide with a built-in.
            p.id = UUID()
            userPresets.append(p)
        }
        persist()
    }

    public func delete(_ preset: AnimationPreset) {
        userPresets.removeAll { $0.id == preset.id }
        persist()
    }

    // MARK: - Disk

    private func load() {
        guard let data = try? Data(contentsOf: fileURL) else { return }
        if let decoded = try? JSONDecoder().decode([AnimationPreset].self, from: data) {
            userPresets = decoded
        }
    }

    private func persist() {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        if let data = try? encoder.encode(userPresets) {
            try? data.write(to: fileURL, options: .atomic)
        }
    }
}
