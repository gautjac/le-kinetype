import SwiftUI

/// Play/pause, restart, loop, a scrubber, and a live timecode readout.
struct Transport: View {
    @EnvironmentObject var editor: EditorModel

    var body: some View {
        HStack(spacing: 14) {
            Button { editor.restart() } label: {
                Image(systemName: "backward.end.fill")
            }
            .buttonStyle(TransportButtonStyle())
            .help(Text(LocalizedStringKey("transport.restart")))

            Button { editor.togglePlay() } label: {
                Image(systemName: editor.isPlaying ? "pause.fill" : "play.fill")
                    .frame(width: 20)
            }
            .buttonStyle(TransportButtonStyle(primary: true))
            .keyboardShortcut(.space, modifiers: [])

            Toggle(isOn: $editor.loops) {
                Image(systemName: "repeat")
            }
            .toggleStyle(.button)
            .buttonStyle(TransportButtonStyle())
            .help(Text(LocalizedStringKey("transport.loop")))

            // Scrubber
            Slider(value: Binding(
                get: { editor.currentTime },
                set: { newVal in
                    editor.pause()
                    editor.currentTime = newVal
                }),
                in: 0...max(editor.clipDuration, 0.001))
                .tint(Theme.accent)

            Text(String(format: "%.2f / %.2f s", editor.currentTime, editor.clipDuration))
                .font(.system(size: 12, weight: .medium).monospacedDigit())
                .foregroundStyle(Theme.textDim)
                .frame(width: 110, alignment: .trailing)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 12)
        .background(Theme.panel)
        .overlay(Rectangle().frame(height: 1).foregroundStyle(Theme.stroke), alignment: .top)
    }
}

struct TransportButtonStyle: ButtonStyle {
    var primary = false
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(primary ? Color.black : Theme.text)
            .frame(width: 34, height: 30)
            .background(primary ? Theme.accent : Theme.panelHi,
                        in: RoundedRectangle(cornerRadius: 8))
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}
