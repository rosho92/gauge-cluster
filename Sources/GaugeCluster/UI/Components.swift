import SwiftUI
import AppKit

enum Palette {
    static let efficiency = Theme.cool        // E-cores: sky
    static let performance = Theme.accent     // P-cores: mint
    static let read = Theme.cool
    static let write = Theme.accent
}

/// Tachometer: 270° sweep with minor/major ticks, a redline zone, a needle,
/// and the readout in the lower bowl.
struct Tachometer: View {
    let fraction: Double?
    var label: String? = nil
    var caption: String? = nil
    var size: CGFloat = 76

    private let start = 135.0, sweep = 270.0

    var body: some View {
        let f = min(max(fraction ?? 0, 0), 1)
        ZStack {
            Canvas { ctx, canvas in
                let c = CGPoint(x: canvas.width / 2, y: canvas.height / 2)
                let r = canvas.width / 2 - 1
                func pt(_ frac: Double, _ radius: CGFloat) -> CGPoint {
                    let a = Angle.degrees(start + sweep * frac).radians
                    return CGPoint(x: c.x + radius * cos(a), y: c.y + radius * sin(a))
                }
                func arc(_ from: Double, _ to: Double, _ radius: CGFloat) -> Path {
                    Path { p in
                        p.addArc(center: c, radius: radius,
                                 startAngle: .degrees(start + sweep * from),
                                 endAngle: .degrees(start + sweep * to), clockwise: false)
                    }
                }
                // Ticks: 20 minor, 5 major; ticks in the redline zone are red.
                for i in 0...20 {
                    let t = Double(i) / 20
                    let major = i % 5 == 0
                    var tick = Path()
                    tick.move(to: pt(t, r))
                    tick.addLine(to: pt(t, r - (major ? 7 : 4)))
                    let color = t >= Theme.redlineStart ? Theme.redline : (major ? Theme.inkDim : Theme.inkFaint)
                    ctx.stroke(tick, with: .color(color), lineWidth: major ? 1.4 : 0.8)
                }
                // Track and redline band.
                ctx.stroke(arc(0, 1, r - 10), with: .color(Theme.hairline), lineWidth: 3)
                ctx.stroke(arc(Theme.redlineStart, 1, r - 10), with: .color(Theme.redline.opacity(0.35)), lineWidth: 3)
            }

            // Value sweep and needle are plain shapes so they animate smoothly.
            Circle()
                .trim(from: 0, to: f * sweep / 360)
                .stroke(f >= Theme.redlineStart ? AnyShapeStyle(Theme.redline) : AnyShapeStyle(Theme.accentGradient),
                        style: StrokeStyle(lineWidth: 3.5, lineCap: .round))
                .rotationEffect(.degrees(start))
                .padding(11)
            Capsule()
                .fill(Theme.ink)
                .frame(width: 1.6, height: size / 2 - 12)
                .offset(y: -(size / 2 - 12) / 2 - 5)
                .rotationEffect(.degrees(start + sweep * f - 270))   // 0° = pointing up
            Circle().fill(Theme.ink).frame(width: 6, height: 6)

            VStack(spacing: 0) {
                Text(label ?? fraction.map(Format.percent) ?? "–")
                    .font(Theme.readout(size * 0.21))
                    .foregroundStyle(Theme.ink)
                if let caption { Text(caption).gaugeLabel(8) }
            }
            .offset(y: size * 0.3)
        }
        .frame(width: size, height: size)
        .animation(.interpolatingSpring(stiffness: 120, damping: 18), value: f)
    }
}

/// "LABEL ....... value" row with optional colour swatch.
struct KV: View {
    let label: String
    let value: String
    var swatch: Color? = nil
    var valueColor: Color? = nil

    init(_ label: String, _ value: String, swatch: Color? = nil, valueColor: Color? = nil) {
        self.label = label; self.value = value; self.swatch = swatch; self.valueColor = valueColor
    }

    var body: some View {
        HStack(spacing: 6) {
            if let swatch { Circle().fill(swatch).frame(width: 7, height: 7) }
            Text(label).gaugeLabel(12)
            Spacer(minLength: 8)
            Text(value)
                .font(Theme.mono(12.5))
                .foregroundStyle(valueColor ?? Theme.ink)
                .lineLimit(1)
        }
    }
}

/// Hairline rule with a tracked label.
struct SubHeader: View {
    let title: String
    init(_ title: String) { self.title = title }
    var body: some View {
        HStack(spacing: 8) {
            Text(title).gaugeLabel(10, color: Theme.inkFaint).fixedSize()
            Rectangle().fill(Theme.hairline).frame(height: 1)
        }
        .padding(.top, 8)
    }
}

/// Collapsible module: a compact summary that's always visible (the combined
/// dashboard) plus the full detail view, expanded in place on click.
struct ModuleSection<Summary: View, Detail: View>: View {
    let title: String
    @AppStorage private var expanded: Bool
    @ViewBuilder var summary: () -> Summary
    @ViewBuilder var detail: () -> Detail

    init(_ title: String, id: String,
         @ViewBuilder summary: @escaping () -> Summary,
         @ViewBuilder detail: @escaping () -> Detail) {
        self.title = title
        self._expanded = AppStorage(wrappedValue: false, "section.\(id).expanded")
        self.summary = summary
        self.detail = detail
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Button {
                withAnimation(.snappy(duration: 0.22)) { expanded.toggle() }
            } label: {
                HStack(spacing: 8) {
                    Text(title).font(Theme.heading()).foregroundStyle(Theme.ink)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.system(size: 10, weight: .bold))
                        .rotationEffect(.degrees(expanded ? 90 : 0))
                        .foregroundStyle(expanded ? Theme.accent : Theme.inkFaint)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            summary()
            if expanded {
                VStack(alignment: .leading, spacing: 6) { detail() }
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .card()
    }
}

/// Two series mirrored around a centre line (e.g. write up / read down).
struct MirroredSparkline: View {
    let up: [Double]
    let down: [Double]
    var upColor: Color = Palette.write
    var downColor: Color = Palette.read

    var body: some View {
        let peak = max(up.max() ?? 0, down.max() ?? 0, 1)
        VStack(spacing: 0) {
            Sparkline(values: up, maxValue: peak, tint: upColor)
            Rectangle().fill(Theme.hairline).frame(height: 1)
            Sparkline(values: down, maxValue: peak, tint: downColor).scaleEffect(y: -1)
        }
        .padding(4)
        .background(Theme.well, in: RoundedRectangle(cornerRadius: 6))
    }
}

/// Per-core shift-light columns: segmented bars that light from the bottom,
/// top segment turns red at redline. E-cores cool, P-cores accent.
struct CoreBars: View {
    let values: [Double]
    var efficiencyCount: Int = 0
    var segments = 8

    var body: some View {
        HStack(alignment: .bottom, spacing: 3) {
            ForEach(values.indices, id: \.self) { i in
                let lit = Int((values[i] * Double(segments)).rounded(.up))
                let base = i < efficiencyCount ? Palette.efficiency : Palette.performance
                VStack(spacing: 1.5) {
                    ForEach((0..<segments).reversed(), id: \.self) { s in
                        RoundedRectangle(cornerRadius: 1)
                            .fill(s < lit ? (s == segments - 1 ? Theme.redline : base) : Theme.hairline)
                    }
                }
            }
        }
        .animation(.easeOut(duration: 0.25), value: values)
    }
}

/// "Process ..... value" table used by every module's top list.
struct ProcessTable: View {
    let rows: [ProcessUsage]
    let value: (ProcessUsage) -> String
    /// Optional amber/coral for hot rows, like Sweeply's Busiest Apps.
    var highlight: ((ProcessUsage) -> Color?)? = nil

    var body: some View {
        VStack(spacing: 5) {
            if rows.isEmpty {
                Text("Sampling…").gaugeLabel(10, color: Theme.inkFaint)
            }
            ForEach(rows) { p in
                HStack(spacing: 8) {
                    AppIcon(pid: p.pid).frame(width: 14, height: 14)
                    Text(p.name).font(.system(size: 12.5)).foregroundStyle(Theme.ink).lineLimit(1)
                    Spacer()
                    Text(value(p)).font(Theme.mono(12.5)).foregroundStyle(highlight?(p) ?? Theme.inkDim)
                }
            }
        }
    }
}

/// App icon for a PID, falling back to a generic executable icon.
struct AppIcon: View {
    let pid: pid_t
    var body: some View {
        if let icon = NSRunningApplication(processIdentifier: pid)?.icon {
            Image(nsImage: icon).resizable()
        } else {
            Image(systemName: "terminal").resizable().scaledToFit().foregroundStyle(Theme.inkFaint)
        }
    }
}
