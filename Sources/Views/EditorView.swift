import SwiftUI

/// The main window: preset library + export on the left, live canvas + transport
/// in the center, the inspector on the right.
struct EditorView: View {
    @EnvironmentObject var editor: EditorModel

    var body: some View {
        HStack(spacing: 0) {
            // Left rail: library + exports.
            ScrollView {
                VStack(spacing: 0) {
                    TitlesPanel()
                    LibraryPanel()
                    ExportPanel()
                }
            }
            .frame(width: 280)
            .background(Theme.bg)

            Divider().overlay(Theme.stroke)

            // Center: canvas + transport.
            VStack(spacing: 0) {
                CanvasView(document: editor.document, time: editor.currentTime,
                           referenceImage: editor.referenceImage,
                           referenceOpacity: editor.referenceOpacity,
                           showSafeGuides: editor.showSafeGuides)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Color.black)
                Transport()
            }

            Divider().overlay(Theme.stroke)

            // Right: inspector.
            Inspector()
                .frame(width: 320)
        }
        .background(Theme.bg)
        .navigationTitle("Le Kinétype")
    }
}
