import SwiftUI
import AppKit

enum MenuBarStyle: String, CaseIterable, Identifiable {
    case compact, detailed
    var id: String { rawValue }
}

/// The always-visible menu bar item. SwiftUI menu bar labels only honour a
/// single Text/Image, so we draw the view and rasterize it into a template
/// image that adapts to light/dark menu bars.
///
/// Compact (default): a tiny tach glyph whose needle tracks CPU, plus CPU %.
/// Detailed: CPU / MEM / GPU stacks, optionally temperature and network.
struct MenuBarLabel: View {
    let snapshot: Snapshot
    @AppStorage("menubar.style") private var style: MenuBarStyle = .compact
    @AppStorage("menubar.v2.showNetwork") private var showNetwork = false
    @AppStorage("menubar.v2.showTemp") private var showTemp = false

    var body: some View {
        if let image = render() {
            Image(nsImage: image)
        } else {
            Text("—")
        }
    }

    @MainActor private func render() -> NSImage? {
        let renderer = ImageRenderer(content: style == .compact ? AnyView(compact) : AnyView(cluster))
        let scale = NSScreen.main?.backingScaleFactor ?? 2
        renderer.scale = scale
        guard let image = renderer.nsImage else { return nil }
        // Pin the image to point size so a Retina render isn't shown at 2x.
        if let rep = image.representations.first, rep.pixelsWide > 0 {
            image.size = NSSize(width: CGFloat(rep.pixelsWide) / scale, height: CGFloat(rep.pixelsHigh) / scale)
        }
        image.isTemplate = true
        return image
    }

    private var compact: some View {
        let f = min(max(snapshot.cpu?.total ?? 0, 0), 1)
        return HStack(spacing: 3) {
            MiniTach(fraction: f).frame(width: 14, height: 14)
            Text(snapshot.cpu.map { Format.percent($0.total) } ?? "–")
                .font(.system(size: 11, weight: .semibold, design: .rounded).monospacedDigit())
                .frame(width: 28, alignment: .leading)
        }
        .foregroundStyle(.black)
        .frame(height: 18)
    }

    private var cluster: some View {
        HStack(spacing: 6) {
            stack("CPU", snapshot.cpu.map { Format.percent($0.total) }, snapshot.cpu?.total)
            stack("MEM", snapshot.memory.map { Format.percent($0.usedFraction) }, snapshot.memory?.usedFraction)
            stack("GPU", snapshot.gpu.map { Format.percent($0.utilization) }, snapshot.gpu?.utilization)
            if showTemp, let t = snapshot.thermal?.cpuTempC {
                stack("TMP", Format.temp(t))
            }
            if showNetwork, let n = snapshot.network {
                VStack(alignment: .trailing, spacing: -1) {
                    Text("↑\(Format.rate(n.bytesOutPerSec))")
                    Text("↓\(Format.rate(n.bytesInPerSec))")
                }
                .font(.system(size: 9, weight: .medium).monospacedDigit())
                .frame(minWidth: 40, alignment: .trailing)
            }
        }
        .foregroundStyle(.black)
        .frame(height: 22)
    }

    /// Tracked label, readout, and a hairline level bar underneath, like a
    /// bar-graph gauge on a dash.
    private func stack(_ title: String, _ value: String?, _ fraction: Double? = nil) -> some View {
        VStack(spacing: 0) {
            Text(title).font(.system(size: 6.5, weight: .semibold)).tracking(0.8)
            Text(value ?? "–").font(.system(size: 10, weight: .semibold, design: .rounded).monospacedDigit())
            if let fraction {
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule().opacity(0.25)
                        Capsule().frame(width: geo.size.width * min(max(fraction, 0), 1))
                    }
                }
                .frame(height: 1.5)
                .padding(.top, 1)
            }
        }
        .frame(width: 28)
    }
}

/// 14pt tach glyph: open arc, faint track, needle at the current value.
private struct MiniTach: View {
    let fraction: Double

    var body: some View {
        Canvas { ctx, size in
            let c = CGPoint(x: size.width / 2, y: size.height / 2)
            let r = size.width / 2 - 1
            func arc(_ to: Double) -> Path {
                Path { p in
                    p.addArc(center: c, radius: r, startAngle: .degrees(135),
                             endAngle: .degrees(135 + 270 * to), clockwise: false)
                }
            }
            ctx.stroke(arc(1), with: .color(.black.opacity(0.3)), lineWidth: 1.6)
            if fraction > 0 {
                ctx.stroke(arc(fraction), with: .color(.black), style: StrokeStyle(lineWidth: 1.6, lineCap: .round))
            }
            let a = Angle.degrees(135 + 270 * fraction).radians
            var needle = Path()
            needle.move(to: c)
            needle.addLine(to: CGPoint(x: c.x + (r - 2.5) * cos(a), y: c.y + (r - 2.5) * sin(a)))
            ctx.stroke(needle, with: .color(.black), style: StrokeStyle(lineWidth: 1.4, lineCap: .round))
            ctx.fill(Path(ellipseIn: CGRect(x: c.x - 1.5, y: c.y - 1.5, width: 3, height: 3)), with: .color(.black))
        }
    }
}
