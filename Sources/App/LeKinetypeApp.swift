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
            CommandGroup(replacing: .newItem) {}
        }
    }
}
