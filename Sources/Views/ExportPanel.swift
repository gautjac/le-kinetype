import SwiftUI
import AppKit
import UniformTypeIdentifiers

/// The export panel: the four real export paths, each with an honest one-line
/// description, plus an oversampling control for the rendered paths.
struct ExportPanel: View {
    @EnvironmentObject var editor: EditorModel
    @State private var scaleIndex = 0   // 0 = 1×, 1 = 2×
    @State private var templateName = "Le Kinétype"

    private var pixelScale: CGFloat { scaleIndex == 1 ? 2 : 1 }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(LocalizedStringKey("panel.export"))
                .font(.system(size: 11, weight: .semibold))
                .textCase(.uppercase).tracking(0.8)
                .foregroundStyle(Theme.textFaint)

            exportRow(titleKey: "export.movie", descKey: "export.movie.desc",
                      icon: "film.fill", tint: Theme.accent) { exportMovie() }

            exportRow(titleKey: "export.fcpxml", descKey: "export.fcpxml.desc",
                      icon: "doc.text.fill", tint: .blue) { exportFCPXML() }

            exportRow(titleKey: "export.glyphFcpxml", descKey: "export.glyphFcpxml.desc",
                      icon: "doc.text.magnifyingglass", tint: .indigo) { exportGlyphFCPXML() }

            exportRow(titleKey: "export.moti", descKey: "export.moti.desc",
                      icon: "square.stack.3d.up.fill", tint: .purple) { installMoti() }

            exportRow(titleKey: "export.png", descKey: "export.png.desc",
                      icon: "photo.stack.fill", tint: .teal) { exportPNG() }

            if editor.titles.count > 1 {
                Divider().overlay(Theme.stroke)
                Text(LocalizedStringKey("export.batch"))
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(Theme.textFaint)
                exportRow(titleKey: "export.batchMovie", descKey: "export.batchMovie.desc",
                          icon: "square.stack.3d.down.right.fill", tint: Theme.accent) {
                    exportAllMovies()
                }
                exportRow(titleKey: "export.batchFCPXML", descKey: "export.batchFCPXML.desc",
                          icon: "doc.on.doc.fill", tint: .blue) { exportAllFCPXML() }
            }

            Field(labelKey: "export.scale") {
                Picker("", selection: $scaleIndex) {
                    Text("1×").tag(0)
                    Text("2×").tag(1)
                }
                .pickerStyle(.segmented)
                .labelsHidden()
            }
            Field(labelKey: "export.templateName") {
                TextField("", text: $templateName)
                    .textFieldStyle(.plain)
                    .font(.system(size: 12))
                    .padding(.horizontal, 8).padding(.vertical, 5)
                    .background(Theme.panelHi, in: RoundedRectangle(cornerRadius: 7))
                    .foregroundStyle(Theme.text)
            }

            if editor.isExporting {
                ProgressView(value: editor.exportProgress)
                    .tint(Theme.accent)
                Text(LocalizedStringKey("export.exporting"))
                    .font(.system(size: 11)).foregroundStyle(Theme.textDim)
            }
            if let msg = editor.lastExportMessage {
                Text(msg)
                    .font(.system(size: 11))
                    .foregroundStyle(editor.lastExportIsError ? .red : .green)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(14)
        .background(Theme.panel, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous)
            .strokeBorder(Theme.stroke, lineWidth: 1))
        .padding(14)
    }

    private func exportRow(titleKey: String, descKey: String, icon: String,
                           tint: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: icon)
                    .font(.system(size: 15))
                    .foregroundStyle(tint)
                    .frame(width: 22)
                VStack(alignment: .leading, spacing: 2) {
                    Text(LocalizedStringKey(titleKey))
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Theme.text)
                    Text(LocalizedStringKey(descKey))
                        .font(.system(size: 10))
                        .foregroundStyle(Theme.textFaint)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer()
            }
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.panelHi, in: RoundedRectangle(cornerRadius: 9))
        }
        .buttonStyle(.plain)
        .disabled(editor.isExporting)
    }

    // MARK: - Save panels

    private func defaultName() -> String {
        let base = editor.document.text
            .replacingOccurrences(of: "\n", with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let cleaned = base.isEmpty ? "Kinetype" : base
        return String(cleaned.prefix(40))
    }

    private func exportMovie() {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [UTType(filenameExtension: "mov") ?? .movie]
        panel.nameFieldStringValue = defaultName() + ".mov"
        if panel.runModal() == .OK, let url = panel.url {
            editor.exportMovie(to: url, pixelScale: pixelScale)
        }
    }

    private func exportFCPXML() {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [UTType(filenameExtension: "fcpxml") ?? .xml]
        panel.nameFieldStringValue = defaultName() + ".fcpxml"
        if panel.runModal() == .OK, let url = panel.url {
            editor.exportFCPXML(to: url)
        }
    }

    private func exportGlyphFCPXML() {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [UTType(filenameExtension: "fcpxml") ?? .xml]
        panel.nameFieldStringValue = defaultName() + " par glyphe.fcpxml"
        if panel.runModal() == .OK, let url = panel.url {
            editor.exportGlyphFCPXML(to: url)
        }
    }

    private func exportPNG() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.canCreateDirectories = true
        panel.prompt = "Exporter"
        if panel.runModal() == .OK, let dir = panel.url {
            let out = dir.appendingPathComponent(defaultName() + " PNG", isDirectory: true)
            editor.exportPNGSequence(to: out, pixelScale: pixelScale)
        }
    }

    private func chooseDirectory() -> URL? {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.canCreateDirectories = true
        panel.prompt = "Exporter"
        return panel.runModal() == .OK ? panel.url : nil
    }

    private func exportAllMovies() {
        if let dir = chooseDirectory() {
            editor.exportAllMovies(to: dir, pixelScale: pixelScale)
        }
    }

    private func exportAllFCPXML() {
        if let dir = chooseDirectory() {
            editor.exportAllFCPXML(to: dir)
        }
    }

    private func installMoti() {
        let name = templateName.trimmingCharacters(in: .whitespaces)
        editor.installMotionTemplate(named: name.isEmpty ? "Le Kinétype" : name)
    }
}
