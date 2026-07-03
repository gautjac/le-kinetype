import Foundation
import CoreGraphics

/// A headless entry point used to prove the render pipeline end-to-end without
/// the UI. Invoked via `LeKinetype -renderSample <output.mov> [-fcpxml <out.fcpxml>]`.
///
/// It renders the default kinetic title to a ProRes 4444 movie (with alpha) and,
/// optionally, writes an FCPXML alongside, then exits. This is what the build
/// verification runs to produce a real sample export.
enum HeadlessRenderer {
    static func runIfRequested() {
        let args = CommandLine.arguments
        guard let idx = args.firstIndex(of: "-renderSample"), idx + 1 < args.count else {
            return
        }
        let outPath = args[idx + 1]
        let outURL = URL(fileURLWithPath: outPath)

        var doc = KinetypeDocument()
        doc.text = "LE KINÉTYPE"
        doc.style.fontName = "Helvetica Neue"
        doc.style.fontSize = 150
        doc.preset = AnimationPreset(name: "Ressort", kind: .springIn,
                                     granularity: .character,
                                     spring: SpringParameters(damping: 0.42, response: 9),
                                     elementDuration: 0.8, stagger: 0.05, startScale: 0)
        doc.fps = 30
        doc.holdSeconds = 0.5

        do {
            fputs("Rendering \(doc.frameCount) frames of ProRes 4444…\n", stderr)
            try MovieExporter(document: doc, pixelScale: 1).export(to: outURL) { p in
                if Int(p * 100) % 20 == 0 {
                    fputs("  \(Int(p * 100))%\n", stderr)
                }
            }
            fputs("Wrote \(outURL.path)\n", stderr)

            if let fidx = args.firstIndex(of: "-fcpxml"), fidx + 1 < args.count {
                let xmlURL = URL(fileURLWithPath: args[fidx + 1])
                try FCPXMLExporter(document: doc).write(to: xmlURL)
                fputs("Wrote \(xmlURL.path)\n", stderr)
            }
            if let gidx = args.firstIndex(of: "-glyphfcpxml"), gidx + 1 < args.count {
                let xmlURL = URL(fileURLWithPath: args[gidx + 1])
                try GlyphFCPXMLExporter(document: doc).write(to: xmlURL)
                fputs("Wrote \(xmlURL.path) (\(doc.elementCount) titles)\n", stderr)
            }
            exit(0)
        } catch {
            fputs("Render failed: \(error.localizedDescription)\n", stderr)
            exit(1)
        }
    }
}
