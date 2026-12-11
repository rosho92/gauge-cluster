import SwiftUI
import AppKit

enum Palette {
    static let efficiency = Color(red: 0.36, green: 0.80, blue: 0.84)   // E-cores
    static let performance = Color(red: 0.42, green: 0.40, blue: 0.93)  // P-cores
    static let read = Color.blue
    static let write = Color.red

    /// Shifts toward warning colours as load rises.
    static func load(_ f: Double, base: Color = .blue) -> Color {
        f < 0.6 ? base : f < 0.85 ? .orange : .red
    }
}

/// Circular gauge with the value in the middle.
struct RingGauge: View {
    let fraction: Double?
    var label: String? = nil
    var tint: Color = .blue
    var size: CGFloat = 64

    var body: some View {
        ZStack {
            Circle().stroke(.quaternary, lineWidth: size * 0.1)
            Circle()
                .trim(from: 0, to: fraction ?? 0)
                .stroke(Palette.load(fraction ?? 0, base: tint),
                        style: StrokeStyle(lineWidth: size * 0.1, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.easeOut(duration: 0.4), value: fraction)
            Text(label ?? fraction.map(Format.percent) ?? "–")
                .font(.system(size: size * 0.24, weight: .semibold).monospacedDigit())
        }
        .frame(width: size, height: size)
    }
}

/// "Label ....... value" row with optional colour swatch.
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
            if let swatch { RoundedRectangle(cornerRadius: 2).fill(swatch).frame(width: 9, height: 9) }
            Text(label).foregroundStyle(.secondary)
            Spacer(minLength: 8)
            Text(value).monospacedDigit().foregroundStyle(valueColor ?? .primary).lineLimit(1)
        }
        .font(.callout)
    }
}

/// Centered divider title ("—— Usage history ——").
struct SubHeader: View {
    let title: String
    init(_ title: String) { self.title = title }
    var body: some View {
        HStack {
            VStack { Divider() }
            Text(title).font(.caption).foregroundStyle(.secondary).fixedSize()
            VStack { Divider() }
        }
        .padding(.top, 4)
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
        VStack(alignment: .leading, spacing: 8) {
            Button {
                withAnimation(.snappy(duration: 0.2)) { expanded.toggle() }
            } label: {
                HStack {
                    Text(title).font(.headline)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .rotationEffect(.degrees(expanded ? 90 : 0))
                        .foregroundStyle(.secondary)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            summary()
            if expanded {
                detail().transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .padding(.vertical, 6)
    }
}

/// Two series mirrored around a center line (e.g. read up / write down).
struct MirroredSparkline: View {
    let up: [Double]
    let down: [Double]
    var upColor: Color = Palette.write
    var downColor: Color = Palette.read

    var body: some View {
        let peak = max(up.max() ?? 0, down.max() ?? 0, 1)
        VStack(spacing: 0) {
            Sparkline(values: up, maxValue: peak, tint: upColor)
            Sparkline(values: down, maxValue: peak, tint: downColor).scaleEffect(y: -1)
        }
        .padding(4)
        .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 6))
    }
}

/// Per-core bars, E-cores and P-cores coloured like the legend.
struct CoreBars: View {
    let values: [Double]
    var efficiencyCount: Int = 0

    var body: some View {
        HStack(alignment: .bottom, spacing: 2) {
            ForEach(values.indices, id: \.self) { i in
                ZStack(alignment: .bottom) {
                    RoundedRectangle(cornerRadius: 2).fill(.quaternary)
                    GeometryReader { geo in
                        VStack {
                            Spacer(minLength: 0)
                            RoundedRectangle(cornerRadius: 2)
                                .fill(i < efficiencyCount ? Palette.efficiency : Palette.performance)
                                .frame(height: max(2, geo.size.height * values[i]))
                        }
                    }
                }
            }
        }
    }
}

/// "Process ..... value" table used by every module's top list.
struct ProcessTable: View {
    let rows: [ProcessUsage]
    let value: (ProcessUsage) -> String

    var body: some View {
        VStack(spacing: 4) {
            if rows.isEmpty {
                Text("Sampling…").font(.caption).foregroundStyle(.tertiary)
            }
            ForEach(rows) { p in
                HStack(spacing: 6) {
                    AppIcon(pid: p.pid).frame(width: 14, height: 14)
                    Text(p.name).lineLimit(1)
                    Spacer()
                    Text(value(p)).monospacedDigit()
                }
                .font(.callout)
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
            Image(systemName: "terminal").resizable().scaledToFit().foregroundStyle(.secondary)
        }
    }
}
