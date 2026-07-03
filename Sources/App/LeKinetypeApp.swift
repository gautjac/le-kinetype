import SwiftUI

@main
struct LeKinetypeApp: App {
    @StateObject private var editor = EditorModel()
    @StateObject private var presets = PresetStore()

    init() {
        // Headless render mode for CI / self-test:
        //   LeKinetype -renderSample <output.mov>
        // Renders the default document to a ProRes 4444 .mov with alpha and exits.
        HeadlessRenderer.runIfRequested()
    }

    var body: some Scene {
        WindowGroup {
            EditorView()
                .environmentObject(editor)
                .environmentObject(presets)
                .frame(minWidth: 1080, minHeight: 720)
                .preferredColorScheme(.dark)
        }
        .windowStyle(.titleBar)
        .windowToolbarStyle(.unified(showsTitle: true))
        .commands {
            CommandGroup(replacing: .newItem) {
                Button(LocalizedStringKey("menu.new")) { editor.newProject() }
                    .keyboardShortcut("n")
                Button(LocalizedStringKey("menu.open")) { editor.openProject() }
                    .keyboardShortcut("o")
            }
            CommandGroup(replacing: .saveItem) {
                Button(LocalizedStringKey("menu.save")) { editor.saveProject() }
                    .keyboardShortcut("s")
                Button(LocalizedStringKey("menu.saveAs")) { editor.saveProjectAs() }
                    .keyboardShortcut("s", modifiers: [.command, .shift])
            }
            CommandGroup(replacing: .undoRedo) {
                Button(LocalizedStringKey("menu.undo")) { editor.undo() }
                    .keyboardShortcut("z")
                    .disabled(!editor.canUndo)
                Button(LocalizedStringKey("menu.redo")) { editor.redo() }
                    .keyboardShortcut("z", modifiers: [.command, .shift])
                    .disabled(!editor.canRedo)
            }
        }
    }
}
