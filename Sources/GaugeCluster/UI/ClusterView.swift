import SwiftUI

/// Instrument-panel layout: a hooded binnacle with CPU and GPU
/// dials on the same 0–100% scale either side of a small centre screen, a
/// row of warning lamps, and a tabbed "trip computer" below that holds each
/// module's full detail.
struct ClusterView: View {
    @Environment(Sampler.self) private var sampler
    @AppStorage("cluster.tab") private var tab: Module = .cpu
    @AppStorage("cluster.ignitionSweep") private var ignitionSweep = true
    /// Overrides every needle during the start-up sweep; nil = live values.
    @State private var sweep: Double?

    private let dialSize: CGFloat = 168

    var body: some View {
        let s = sampler.latest
        VStack(spacing: 0) {
            binnacle(s)
                .padding(.horizontal, 12)
            tabs(s)
                .padding(.horizontal, 14)
                .padding(.top, 12)
            tripComputer
                .padding(.horizontal, 14)
                .padding(.top, 10)
                .padding(.bottom, 4)
        }
        .onAppear(perform: startSweep)
    }

    // MARK: Ignition sweep

    /// Like a car's self-test: needles swing to full scale and settle back
    /// onto the live readings each time the panel opens.
    private func startSweep() {
        guard ignitionSweep, !DashboardSnapshot.isRendering else { return }
        sweep = 0
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { sweep = 1 }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.75) { sweep = nil }
    }

    // MARK: Binnacle

    private func binnacle(_ s: Snapshot) -> some View {
        VStack(spacing: 6) {
            HStack(alignment: .center, spacing: 8) {
                cpuDial(s)
                centreScreen(s)
                gpuDial(s)
            }
            HStack(alignment: .top, spacing: 8) {
                cpuLegend(s.cpu).frame(width: dialSize)
                Spacer().frame(width: 124)
                gpuLegend(s.gpu).frame(width: dialSize)
            }
            telltales(s)
                .padding(.top, 4)
        }
        .padding(.horizontal, 10)
        .padding(.top, 14)
        .padding(.bottom, 10)
        .background(
            UnevenRoundedRectangle(topLeadingRadius: 90, bottomLeadingRadius: 22,
                                   bottomTrailingRadius: 22, topTrailingRadius: 90, style: .continuous)
                .fill(RadialGradient(colors: [Color.black.opacity(0.34), Color.black.opacity(0.12)],
                                     center: .top, startRadius: 0, endRadius: 360))
        )
        .overlay(
            UnevenRoundedRectangle(topLeadingRadius: 90, bottomLeadingRadius: 22,
                                   bottomTrailingRadius: 22, topTrailingRadius: 90, style: .continuous)
                .stroke(Color.white.opacity(0.07), lineWidth: 1)
        )
    }

    /// Both dials read the same way: percent of full load.
    private static let percentScale = ["0", "20", "40", "60", "80", "100"]

    private func cpuDial(_ s: Snapshot) -> some View {
        // The needle is the whole CPU. On Apple silicon the two arcs split it
        // into core types, in the same colors as the CPU tab's core bars.
        var arcs: [DialArc] = []
        if let e = s.cpu?.efficiency, let p = s.cpu?.performance {
            arcs = [DialArc(fraction: sweep ?? p, color: Palette.performance),
                    DialArc(fraction: sweep ?? e, color: Palette.efficiency)]
        }
        return ClusterDial(fraction: sweep ?? s.cpu?.total ?? 0,
                           arcs: arcs,
                           labels: Self.percentScale,
                           size: dialSize) {
            dialReadout("CPU", s.cpu?.total)
        }
    }

    private func gpuDial(_ s: Snapshot) -> some View {
        ClusterDial(fraction: sweep ?? s.gpu?.utilization ?? 0,
                    labels: Self.percentScale,
                    size: dialSize) {
            dialReadout("GPU", s.gpu?.utilization)
        }
    }

    private func dialReadout(_ title: String, _ value: Double?) -> some View {
        VStack(spacing: 1) {
            Text(value.map(Format.percent) ?? "–")
                .font(Theme.readout(22))
                .foregroundStyle(Theme.ink)
                .contentTransition(.numericText())
            Text(title)
                .font(.system(size: 10, weight: .bold))
                .tracking(1.4)
                .foregroundStyle(Theme.inkDim)
        }
    }

    // MARK: Dial legends

    @ViewBuilder private func cpuLegend(_ c: CPUStats?) -> some View {
        VStack(spacing: 3) {
            if let c, let e = c.efficiency, let p = c.performance {
                legendRow("Performance", Format.percent(p), swatch: Palette.performance)
                legendRow("Efficiency", Format.percent(e), swatch: Palette.efficiency)
            } else {
                // Intel: one kind of core, so split by who is using it.
                legendRow("User", c.map { Format.percent($0.user) } ?? "–")
                legendRow("System", c.map { Format.percent($0.system) } ?? "–")
            }
        }
    }

    private func gpuLegend(_ g: GPUStats?) -> some View {
        VStack(spacing: 3) {
            legendRow("Renderer", g?.rendererUtilization.map(Format.percent) ?? "–")
            legendRow("Memory in use", g?.memoryUsed.map(Format.bytes) ?? "–")
        }
    }

    private func legendRow(_ label: String, _ value: String, swatch: Color? = nil) -> some View {
        HStack(spacing: 5) {
            if let swatch { Circle().fill(swatch).frame(width: 6, height: 6) }
            Text(label).font(Theme.label(10)).foregroundStyle(Theme.inkDim).lineLimit(1)
            Spacer(minLength: 4)
            Text(value).font(Theme.mono(10.5).weight(.semibold)).foregroundStyle(Theme.ink)
        }
        .padding(.horizontal, 14)
    }

    // MARK: Centre screen

    private func centreScreen(_ s: Snapshot) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            thermalGear(s.thermal?.state)
            Rectangle().fill(Theme.hairline).frame(height: 1)
            MeterRow(title: "RAM",
                     value: s.memory.map { Format.bytes($0.used) } ?? "–",
                     fraction: sweep ?? s.memory?.usedFraction,
                     tint: AnyShapeStyle(pressureColor(s.memory?.pressure)))
            SegmentGauge(title: "TEMP",
                         value: s.thermal?.cpuTempC.map(Format.temp) ?? "–",
                         fraction: sweep ?? s.thermal?.cpuTempC.map { ($0 - 30) / 75 },
                         low: "C", high: "H")
            if let b = s.battery {
                SegmentGauge(title: "FUEL", value: Format.percent(b.level),
                             fraction: sweep ?? b.level, low: "E", high: "F", warnHigh: false)
            }
            networkRow(s.network)
        }
        .padding(10)
        .frame(width: 124)
        .background(Color.black.opacity(0.35), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(Color.white.opacity(0.07), lineWidth: 1))
    }

    private func networkRow(_ n: NetworkStats?) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text("NETWORK").font(.system(size: 8.5, weight: .bold)).tracking(1.2).foregroundStyle(Theme.inkDim)
            HStack(spacing: 0) {
                rate("arrow.down", n?.bytesInPerSec, Palette.read)
                Spacer(minLength: 4)
                rate("arrow.up", n?.bytesOutPerSec, Palette.write)
            }
        }
        .help("Download and upload, per second")
    }

    private func rate(_ symbol: String, _ bytesPerSec: Double?, _ color: Color) -> some View {
        HStack(spacing: 2) {
            Image(systemName: symbol).font(.system(size: 8, weight: .bold)).foregroundStyle(color)
            Text(bytesPerSec.map(Format.rate) ?? "–")
                .font(Theme.mono(10.5).weight(.semibold))
                .foregroundStyle(Theme.ink)
                .lineLimit(1)
        }
    }

    /// The thermal state shown like a gear indicator: N when nominal, then
    /// 1–3 as macOS starts to throttle.
    private func thermalGear(_ state: ProcessInfo.ThermalState?) -> some View {
        let lamp: (gear: String, word: String, color: Color) = switch state {
        case .fair: ("1", "warm", Theme.caution)
        case .serious: ("2", "throttling", Theme.caution)
        case .critical: ("3", "critical", Theme.redline)
        case .nominal: ("N", "nominal", Theme.accent)
        default: ("–", "unknown", Theme.inkFaint)
        }
        return HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 1) {
                Text("THERMAL").font(.system(size: 8.5, weight: .bold)).tracking(1.2).foregroundStyle(Theme.inkDim)
                Text(lamp.word).font(.system(size: 9.5, weight: .medium)).foregroundStyle(lamp.color)
            }
            Spacer()
            Text(lamp.gear)
                .font(.system(size: 24, weight: .bold, design: .rounded))
                .foregroundStyle(lamp.color)
                .shadow(color: lamp.color.opacity(0.5), radius: 4)
        }
        .help("macOS thermal state")
    }

    private func pressureColor(_ p: MemoryPressure?) -> Color {
        switch p {
        case .warning: Theme.caution
        case .critical: Theme.redline
        default: Theme.cool
        }
    }

    // MARK: Warning lamps

    private func telltales(_ s: Snapshot) -> some View {
        let state = s.thermal?.state
        let thermal: Color? = switch state {
        case .fair, .serious: Theme.caution
        case .critical: Theme.redline
        default: nil
        }
        let memory: Color? = switch s.memory?.pressure {
        case .warning: Theme.caution
        case .critical: Theme.redline
        default: nil
        }
        let swap: Color? = (s.memory?.swapUsed ?? 0) > 1 << 30 ? Theme.caution : nil
        let fanHigh = s.thermal?.fans.contains { $0.maxRPM > 0 && $0.rpm > $0.maxRPM * 0.7 } ?? false
        let disk: Color? = {
            guard let f = s.disk?.usedFraction else { return nil }
            return f >= 0.95 ? Theme.redline : f >= 0.9 ? Theme.caution : nil
        }()
        let battery: Color? = {
            guard let b = s.battery else { return nil }
            if b.isCharging { return Theme.accent }
            if !b.isPluggedIn && b.level <= 0.1 { return Theme.redline }
            if !b.isPluggedIn && b.level <= 0.2 { return Theme.caution }
            return nil
        }()
        let offline: Color? = s.network != nil && s.network?.primaryInterface == nil ? Theme.caution : nil
        let redline: Color? = (s.cpu?.total ?? 0) >= Theme.redlineStart ? Theme.redline : nil

        return HStack(spacing: 14) {
            TellTale(symbol: "thermometer.medium", help: "Thermal throttling", color: thermal)
            TellTale(symbol: "memorychip", help: "Memory pressure", color: memory)
            TellTale(symbol: "arrow.left.arrow.right", help: "Heavy swap use (over 1 GB)", color: swap)
            TellTale(symbol: "fan.fill", help: "Fans above 70%", color: fanHigh ? Theme.caution : nil)
            TellTale(symbol: "internaldrive", help: "Startup disk nearly full", color: disk)
            TellTale(symbol: s.battery?.isCharging == true ? "battery.100.bolt" : "battery.25",
                     help: s.battery?.isCharging == true ? "Charging" : "Battery low", color: battery)
            TellTale(symbol: "wifi.slash", help: "Offline", color: offline)
            TellTale(symbol: "exclamationmark.triangle.fill", help: "CPU at redline", color: redline)
        }
    }

    // MARK: Trip computer

    private func tabs(_ s: Snapshot) -> some View {
        HStack(spacing: 2) {
            ForEach(Module.allCases.filter { $0 != .battery || s.battery != nil }) { m in
                Button {
                    withAnimation(.snappy(duration: 0.2)) { tab = m }
                } label: {
                    VStack(spacing: 5) {
                        Text(m.tab)
                            .font(.system(size: 9.5, weight: .bold))
                            .tracking(1.2)
                            .foregroundStyle(tab == m ? Theme.ink : Theme.inkFaint)
                        Capsule()
                            .fill(tab == m ? AnyShapeStyle(Theme.accentGradient) : AnyShapeStyle(Color.clear))
                            .frame(height: 2)
                    }
                    .frame(maxWidth: .infinity)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var tripComputer: some View {
        VStack(alignment: .leading, spacing: 8) {
            ModuleContent(module: tab, part: .summary, showGauge: false)
            ModuleContent(module: tab, part: .detail)
        }
        .card()
        .id(tab)
    }
}
