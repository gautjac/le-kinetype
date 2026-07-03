import SwiftUI

/// The sleek dark motion-tool palette.
enum Theme {
    static let bg = Color(red: 0.07, green: 0.07, blue: 0.09)
    static let panel = Color(red: 0.11, green: 0.11, blue: 0.13)
    static let panelHi = Color(red: 0.15, green: 0.15, blue: 0.18)
    static let stroke = Color.white.opacity(0.07)
    static let accent = Color(red: 0.98, green: 0.42, blue: 0.24)   // warm ember
    static let accentDim = Color(red: 0.98, green: 0.42, blue: 0.24).opacity(0.18)
    static let text = Color.white.opacity(0.92)
    static let textDim = Color.white.opacity(0.5)
    static let textFaint = Color.white.opacity(0.32)
}

/// A titled section container used across the inspector.
struct Section<Content: View>: View {
    let titleKey: String
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(LocalizedStringKey(titleKey))
                .font(.system(size: 11, weight: .semibold))
                .textCase(.uppercase)
                .tracking(0.8)
                .foregroundStyle(Theme.textFaint)
            content
        }
        .padding(14)
        .background(Theme.panel, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous)
            .strokeBorder(Theme.stroke, lineWidth: 1))
    }
}

/// A labelled row with a trailing control.
///
/// Use for controls that compress gracefully (sliders, color wells, menu
/// pickers). For controls with a large fixed minimum width — segmented
/// pickers, especially localized ones — use `StackedField` instead, so the
/// control gets the full panel width rather than overflowing the inspector.
struct Field<Control: View>: View {
    let labelKey: String
    var value: String? = nil
    @ViewBuilder var control: Control

    var body: some View {
        HStack(spacing: 8) {
            Text(LocalizedStringKey(labelKey))
                .font(.system(size: 12))
                .foregroundStyle(Theme.textDim)
                .frame(width: 96, alignment: .leading)
            control
            if let value {
                Text(value)
                    .font(.system(size: 11, weight: .medium).monospacedDigit())
                    .foregroundStyle(Theme.textFaint)
                    .frame(width: 44, alignment: .trailing)
            }
        }
    }
}

/// A labelled control that stacks the label above a full-width control.
///
/// This is the layout for wide controls (segmented pickers) that would
/// otherwise overflow the fixed-width inspector when placed beside a label
/// column. An optional trailing `value` rides on the label row.
struct StackedField<Control: View>: View {
    let labelKey: String
    var value: String? = nil
    @ViewBuilder var control: Control

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Text(LocalizedStringKey(labelKey))
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.textDim)
                if let value {
                    Spacer(minLength: 8)
                    Text(value)
                        .font(.system(size: 11, weight: .medium).monospacedDigit())
                        .foregroundStyle(Theme.textFaint)
                }
            }
            control
                .frame(maxWidth: .infinity)
        }
    }
}
