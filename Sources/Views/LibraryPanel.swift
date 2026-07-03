import SwiftUI

/// The preset library: built-ins + Jac's saved presets. Click to apply; save the
/// current animation as a new named preset.
struct LibraryPanel: View {
    @EnvironmentObject var editor: EditorModel
    @EnvironmentObject var store: PresetStore
    @State private var newName: String = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(LocalizedStringKey("panel.library"))
                .font(.system(size: 11, weight: .semibold))
                .textCase(.uppercase).tracking(0.8)
                .foregroundStyle(Theme.textFaint)

            Text(LocalizedStringKey("library.builtIn"))
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(Theme.textFaint)
            presetGrid(AnimationPreset.builtIns, deletable: false)

            if !store.userPresets.isEmpty {
                Text(LocalizedStringKey("library.custom"))
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(Theme.textFaint)
                presetGrid(store.userPresets, deletable: true)
            }

            Divider().overlay(Theme.stroke)

            HStack(spacing: 8) {
                TextField(LocalizedStringKey("library.newName"), text: $newName)
                    .textFieldStyle(.plain)
                    .font(.system(size: 12))
                    .padding(.horizontal, 8).padding(.vertical, 6)
                    .background(Theme.panelHi, in: RoundedRectangle(cornerRadius: 7))
                    .foregroundStyle(Theme.text)
                Button {
                    var p = editor.document.preset
                    p.id = UUID()
                    p.name = newName.isEmpty ? p.kind.rawValue.capitalized : newName
                    store.save(p)
                    newName = ""
                } label: {
                    Text(LocalizedStringKey("library.save"))
                        .font(.system(size: 12, weight: .medium))
                }
                .buttonStyle(.borderedProminent)
                .tint(Theme.accent)
            }
        }
        .padding(14)
        .background(Theme.panel, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous)
            .strokeBorder(Theme.stroke, lineWidth: 1))
        .padding(14)
    }

    private func presetGrid(_ presets: [AnimationPreset], deletable: Bool) -> some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 92), spacing: 8)], spacing: 8) {
            ForEach(presets) { preset in
                Button { editor.apply(preset: preset) } label: {
                    VStack(spacing: 4) {
                        Text(preset.name)
                            .font(.system(size: 11, weight: .medium))
                            .lineLimit(1)
                            .foregroundStyle(Theme.text)
                        Text(LocalizedStringKey(preset.granularity.labelKey))
                            .font(.system(size: 9))
                            .foregroundStyle(Theme.textFaint)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .background(isCurrent(preset) ? Theme.accentDim : Theme.panelHi,
                                in: RoundedRectangle(cornerRadius: 9))
                    .overlay(RoundedRectangle(cornerRadius: 9)
                        .strokeBorder(isCurrent(preset) ? Theme.accent : .clear, lineWidth: 1))
                }
                .buttonStyle(.plain)
                .contextMenu {
                    if deletable {
                        Button(role: .destructive) {
                            store.delete(preset)
                        } label: { Text(LocalizedStringKey("library.delete")) }
                    }
                }
            }
        }
    }

    private func isCurrent(_ p: AnimationPreset) -> Bool {
        editor.document.preset.id == p.id
    }
}
