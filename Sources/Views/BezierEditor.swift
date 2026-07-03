import SwiftUI

/// A draggable cubic-bezier curve editor for the `.custom` easing. Drag the two
/// handles to shape the timing curve; the graph plots input time (x) against
/// eased output (y), with headroom above/below 0–1 so overshoot is visible.
struct BezierEditor: View {
    @Binding var bezier: BezierParameters

    // Visible output range (allows overshoot beyond 0…1).
    private let yLo = -0.35, yHi = 1.35
    private let pad: CGFloat = 20
    private let height: CGFloat = 190

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            GeometryReader { geo in
                let w = geo.size.width, h = geo.size.height
                ZStack {
                    plot(w: w, h: h)
                    handle(point: CGPoint(x: bezier.x1, y: bezier.y1), color: Theme.accent,
                           w: w, h: h) { bx, by in bezier.x1 = bx; bezier.y1 = by }
                    handle(point: CGPoint(x: bezier.x2, y: bezier.y2), color: .cyan,
                           w: w, h: h) { bx, by in bezier.x2 = bx; bezier.y2 = by }
                }
            }
            .frame(height: height)

            Text(String(format: "cubic-bezier(%.2f, %.2f, %.2f, %.2f)",
                        bezier.x1, bezier.y1, bezier.x2, bezier.y2))
                .font(.system(size: 10, design: .monospaced))
                .foregroundStyle(Theme.textFaint)

            HStack(spacing: 6) {
                presetChip("easing.easeIn", BezierParameters(x1: 0.42, y1: 0, x2: 1, y2: 1))
                presetChip("easing.easeOut", BezierParameters(x1: 0, y1: 0, x2: 0.58, y2: 1))
                presetChip("easing.easeInOut", .easeInOut)
                presetChip("easing.back", BezierParameters(x1: 0.34, y1: 1.56, x2: 0.64, y2: 1))
            }
        }
    }

    // MARK: - Coordinate mapping (bezier space → view space)

    private func toView(_ p: CGPoint, w: CGFloat, h: CGFloat) -> CGPoint {
        let vx = pad + CGFloat(p.x) * (w - 2 * pad)
        let frac = (Double(p.y) - yLo) / (yHi - yLo)
        let vy = h - (pad + CGFloat(frac) * (h - 2 * pad))
        return CGPoint(x: vx, y: vy)
    }

    private func toBezier(_ v: CGPoint, w: CGFloat, h: CGFloat) -> (Double, Double) {
        let bx = min(max(Double((v.x - pad) / (w - 2 * pad)), 0), 1)   // x stays a valid timing fn
        let frac = Double((h - v.y - pad) / (h - 2 * pad))
        let by = min(max(yLo + frac * (yHi - yLo), yLo), yHi)
        return (bx, by)
    }

    // MARK: - Pieces

    private func plot(w: CGFloat, h: CGFloat) -> some View {
        let p0 = toView(CGPoint(x: 0, y: 0), w: w, h: h)
        let p3 = toView(CGPoint(x: 1, y: 1), w: w, h: h)
        let c1 = toView(CGPoint(x: bezier.x1, y: bezier.y1), w: w, h: h)
        let c2 = toView(CGPoint(x: bezier.x2, y: bezier.y2), w: w, h: h)
        return ZStack {
            RoundedRectangle(cornerRadius: 8)
                .fill(Theme.panelHi)
                .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Theme.stroke, lineWidth: 1))

            // Baselines for y = 0 and y = 1, plus the linear diagonal.
            Path { path in
                path.move(to: CGPoint(x: p0.x, y: p0.y)); path.addLine(to: CGPoint(x: p3.x, y: p0.y))
                path.move(to: CGPoint(x: p0.x, y: p3.y)); path.addLine(to: CGPoint(x: p3.x, y: p3.y))
            }.stroke(Theme.stroke, lineWidth: 1)
            Path { path in path.move(to: p0); path.addLine(to: p3) }
                .stroke(Theme.textFaint.opacity(0.4), style: StrokeStyle(lineWidth: 1, dash: [3, 3]))

            // Handle guide lines.
            Path { path in
                path.move(to: p0); path.addLine(to: c1)
                path.move(to: p3); path.addLine(to: c2)
            }.stroke(Theme.textFaint, lineWidth: 1)

            // The eased curve, sampled by input x.
            Path { path in
                path.move(to: p0)
                let steps = 64
                for i in 0...steps {
                    let x = Double(i) / Double(steps)
                    let y = bezier.y(forX: x)
                    path.addLine(to: toView(CGPoint(x: x, y: y), w: w, h: h))
                }
            }.stroke(Theme.accent, lineWidth: 2)
        }
    }

    private func handle(point p: CGPoint, color: Color, w: CGFloat, h: CGFloat,
                        set: @escaping (Double, Double) -> Void) -> some View {
        let v = toView(p, w: w, h: h)
        return Circle()
            .fill(color)
            .overlay(Circle().strokeBorder(.white.opacity(0.85), lineWidth: 1.5))
            .frame(width: 14, height: 14)
            .position(v)
            .gesture(DragGesture(minimumDistance: 0).onChanged { g in
                let (bx, by) = toBezier(g.location, w: w, h: h)
                set(bx, by)
            })
    }

    private func presetChip(_ key: String, _ b: BezierParameters) -> some View {
        Button { bezier = b } label: {
            Text(LocalizedStringKey(key))
                .font(.system(size: 9))
                .lineLimit(1)
                .padding(.horizontal, 6).padding(.vertical, 4)
                .frame(maxWidth: .infinity)
                .background(Theme.panelHi, in: RoundedRectangle(cornerRadius: 6))
                .foregroundStyle(Theme.textDim)
        }
        .buttonStyle(.plain)
    }
}
