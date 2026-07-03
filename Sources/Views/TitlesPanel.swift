import SwiftUI

/// The project's titles: select, add, duplicate, rename, delete. A documentary
/// has many supers, so a project holds many titles and edits one at a time.
struct TitlesPanel: View {
    @EnvironmentObject var editor: EditorModel

    private var activeName: Binding<String> {
        Binding(get: { editor.activeTitle?.name ?? "" },
                set: { editor.renameActiveTitle($0) })
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(LocalizedStringKey("panel.titles"))
                .font(.system(size: 11, weight: .semibold))
                .textCase(.uppercase).tracking(0.8)
                .foregroundStyle(Theme.textFaint)

            ForEach(editor.titles) { t in
                titleRow(t)
            }

            TextField(LocalizedStringKey("titles.rename"), text: activeName)
                .textFieldStyle(.plain)
                .font(.system(size: 12))
                .padding(.horizontal, 8).padding(.vertical, 6)
                .background(Theme.panelHi, in: RoundedRectangle(cornerRadius: 7))
                .foregroundStyle(Theme.text)

            HStack(spacing: 8) {
                smallButton("titles.add", systemImage: "plus") { editor.addTitle() }
                smallButton("titles.duplicate", systemImage: "plus.square.on.square") {
                    editor.duplicateActiveTitle()
                }
            }
        }
        .padding(14)
        .background(Theme.panel, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous)
            .strokeBorder(Theme.stroke, lineWidth: 1))
        .padding(14)
    }

    private func titleRow(_ t: TitleDoc) -> some View {
        let isActive = t.id == editor.activeTitleID
        return HStack(spacing: 6) {
            Button { editor.selectTitle(t.id) } label: {
                HStack(spacing: 6) {
                    Image(systemName: "textformat")
                        .font(.system(size: 10))
                        .foregroundStyle(isActive ? Theme.accent : Theme.textFaint)
                    Text(t.name.isEmpty ? "—" : t.name)
                        .font(.system(size: 12, weight: isActive ? .semibold : .regular))
                        .lineLimit(1)
                        .foregroundStyle(isActive ? Theme.text : Theme.textDim)
                    Spacer()
                }
                .padding(.horizontal, 8).padding(.vertical, 6)
                .background(isActive ? Theme.accentDim : Theme.panelHi,
                            in: RoundedRectangle(cornerRadius: 7))
                .overlay(RoundedRectangle(cornerRadius: 7)
                    .strokeBorder(isActive ? Theme.accent : .clear, lineWidth: 1))
            }
            .buttonStyle(.plain)

            if editor.titles.count > 1 {
                Button { editor.deleteTitle(t.id) } label: {
                    Image(systemName: "trash")
                        .font(.system(size: 10))
                        .foregroundStyle(Theme.textFaint)
                        .frame(width: 24, height: 24)
                }
                .buttonStyle(.plain)
                .help(Text(LocalizedStringKey("titles.delete")))
            }
        }
    }

    private func smallButton(_ key: String, systemImage: String,
                             action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 4) {
                Image(systemName: systemImage).font(.system(size: 10))
                Text(LocalizedStringKey(key)).font(.system(size: 11, weight: .medium))
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 6)
            .background(Theme.panelHi, in: RoundedRectangle(cornerRadius: 7))
            .foregroundStyle(Theme.text)
        }
        .buttonStyle(.plain)
    }
}
