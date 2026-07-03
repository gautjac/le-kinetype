import SwiftUI
import AppKit

/// A button that opens the system font panel and reports the chosen font family.
struct FontPickerButton: View {
    @Binding var fontName: String
    var fontSize: Double

    var body: some View {
        Button {
            FontPanelController.shared.present(current: fontName, size: fontSize) { name in
                fontName = name
            }
        } label: {
            HStack {
                Text(fontName)
                    .font(.system(size: 12))
                    .lineLimit(1)
                    .foregroundStyle(Theme.text)
                Spacer()
                Image(systemName: "textformat")
                    .font(.system(size: 11))
                    .foregroundStyle(Theme.textDim)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .background(Theme.panelHi, in: RoundedRectangle(cornerRadius: 7))
        }
        .buttonStyle(.plain)
    }
}

/// Bridges NSFontPanel, which is a shared singleton with a target/action model.
@MainActor
final class FontPanelController: NSObject {
    static let shared = FontPanelController()
    private var callback: ((String) -> Void)?

    func present(current: String, size: Double, onChange: @escaping (String) -> Void) {
        self.callback = onChange
        let fm = NSFontManager.shared
        fm.target = self
        fm.action = #selector(changeFontFamily(_:))
        let font = NSFont(name: current, size: CGFloat(size)) ?? NSFont.systemFont(ofSize: CGFloat(size))
        fm.setSelectedFont(font, isMultiple: false)
        NSFontPanel.shared.orderFront(nil)
    }

    @objc func changeFontFamily(_ sender: NSFontManager) {
        let converted = sender.convert(NSFont.systemFont(ofSize: 12))
        // Prefer the family name so we don't bake in a specific weight face.
        let name = converted.familyName ?? converted.fontName
        callback?(name)
    }
}

/// A compact color well bound to our `RGBAColor` model.
struct ColorWell: NSViewRepresentable {
    @Binding var color: RGBAColor

    func makeNSView(context: Context) -> NSColorWell {
        let well = NSColorWell()
        well.color = nsColor
        well.target = context.coordinator
        well.action = #selector(Coordinator.changed(_:))
        return well
    }

    func updateNSView(_ nsView: NSColorWell, context: Context) {
        let c = nsColor
        if nsView.color != c { nsView.color = c }
    }

    private var nsColor: NSColor {
        NSColor(srgbRed: color.r, green: color.g, blue: color.b, alpha: color.a)
    }

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    final class Coordinator: NSObject {
        let parent: ColorWell
        init(_ parent: ColorWell) { self.parent = parent }
        @objc func changed(_ sender: NSColorWell) {
            let c = sender.color.usingColorSpace(.sRGB) ?? sender.color
            parent.color = RGBAColor(r: Double(c.redComponent),
                                     g: Double(c.greenComponent),
                                     b: Double(c.blueComponent),
                                     a: Double(c.alphaComponent))
        }
    }
}
