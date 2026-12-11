import SwiftUI
import AppKit

/// The combined dashboard: every module on one scrolling panel. Each module
/// shows a compact summary and expands in place to the full detail view
/// (history, breakdowns, top processes), so nothing needs a separate popover.
struct PopoverView: View {
    @Environment(Sampler.self) private var sampler
    /// Measured height of the module stack. MenuBarExtra windows size to the
    /// content's ideal size, and a bare ScrollView's ideal height is ~0, so we
    /// size the scroll area explicitly: content height, capped to the screen.
    @State private var contentHeight: CGFloat = 600
    @AppStorage("history.range") private var range: HistoryRange = .fiveMinutes

    var body: some View {
        let s = sampler.latest
        VStack(spacing: 0) {
            header
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    cpu(s)
                    gpu(s)
                    memory(s)
                    disk(s)
                    sensors(s)
                    network(s)
                    if s.battery != nil { battery(s) }
                }
                .padding(.horizontal, 14)
                .padding(.bottom, 4)
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { contentHeight = $0 }
            }
            .scrollIndicators(.never)
            .frame(height: min(contentHeight, maxScrollHeight))
            footer
        }
        .frame(width: 360)
        .background(Theme.background)
        .foregroundStyle(Theme.ink)
        .preferredColorScheme(.dark)
    }

    /// Screen height minus room for the menu bar, header and footer.
    private var maxScrollHeight: CGFloat {
        (NSScreen.main?.visibleFrame.height ?? 900) - 140
    }

    private var header: some View {
        HStack(spacing: 8) {
            Image(systemName: "gauge.with.dots.needle.67percent")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Theme.accentGradient)
            Text("Gauge Cluster").font(Theme.heading(16)).foregroundStyle(Theme.ink)
            Spacer()
            // History range for the CPU / GPU / RAM graphs.
            HStack(spacing: 4) {
                ForEach(HistoryRange.allCases) { r in
                    Button(r.rawValue) { range = r }
                        .buttonStyle(OutlineButtonStyle(active: range == r))
                }
            }
            let state = sampler.latest.thermal?.state
            // Warning-lamp style: dim when nominal, lit when the system is throttling.
            HStack(spacing: 5) {
                Circle().fill(thermalColor(state)).frame(width: 6, height: 6)
                    .shadow(color: thermalColor(state).opacity(state == .serious || state == .critical ? 0.8 : 0), radius: 4)
                    .help("Thermal state: \(thermalLabel(state))")
            }
        }
        .padding(.horizontal, 16).padding(.top, 14).padding(.bottom, 10)
    }

    private func thermalColor(_ state: ProcessInfo.ThermalState?) -> Color {
        switch state {
        case .critical: Theme.redline
        case .serious: Theme.caution
        case .fair: Theme.caution.opacity(0.6)
        default: Theme.accent
        }
    }

    // MARK: CPU

    private func cpu(_ s: Snapshot) -> some View {
        ModuleSection("CPU", id: "cpu") {
            HStack(spacing: 16) {
                Tachometer(fraction: s.cpu?.total, caption: "load")
                VStack(spacing: 3) {
                    KV("Usage", s.cpu.map { Format.percent($0.total) } ?? "–")
                    KV("Idle", s.cpu.map { Format.percent($0.idle) } ?? "–")
                    if let e = s.cpu?.efficiency { KV("E-cores", Format.percent(e), swatch: Palette.efficiency) }
                    if let p = s.cpu?.performance { KV("P-cores", Format.percent(p), swatch: Palette.performance) }
                }
            }
            TimeChart(points: sampler.cpuHistory.points(range), range: range).frame(height: 70)
            if let c = s.cpu {
                CoreBars(values: c.perCore, efficiencyCount: c.efficiencyCoreCount).frame(height: 30)
            }
        } detail: {
            if let c = s.cpu {
                VStack(spacing: 3) {
                    if let t = s.thermal?.cpuTempC { KV("Temperature", Format.temp(t)) }
                    KV("Uptime", Format.duration(c.uptime))
                }
                SubHeader("Details")
                VStack(spacing: 3) {
                    KV("System", Format.percent(c.system), swatch: Theme.accent)
                    KV("User", Format.percent(c.user), swatch: Theme.cool)
                    KV("Idle", Format.percent(c.idle), swatch: Theme.inkFaint)
                }
                SubHeader("Average load")
                HStack {
                    ForEach(0..<min(3, c.loadAverage.count), id: \.self) { i in
                        VStack {
                            Text(["1 min", "5 min", "15 min"][i]).gaugeLabel(10)
                            Text(String(format: "%.2f", c.loadAverage[i])).font(Theme.readout(17)).foregroundStyle(Theme.ink)
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
                // TODO: per-cluster frequency via IOReport ("CPU Stats" / "CPU Core Performance States").
                SubHeader("Top processes")
                ProcessTable(rows: s.processes.byCPU, value: { String(format: "%.1f%%", $0.cpu * 100) },
                             highlight: { $0.cpu >= 1 ? Theme.redline : $0.cpu >= 0.5 ? Theme.caution : nil })
            }
        }
    }

    // MARK: GPU

    private func gpu(_ s: Snapshot) -> some View {
        ModuleSection("GPU", id: "gpu") {
            HStack(spacing: 16) {
                Tachometer(fraction: s.gpu?.utilization, caption: "util")
                VStack(spacing: 3) {
                    KV("Usage", s.gpu.map { Format.percent($0.utilization) } ?? "–")
                    if let r = s.gpu?.rendererUtilization { KV("Renderer", Format.percent(r)) }
                    if let t = s.gpu?.tilerUtilization { KV("Tiler", Format.percent(t)) }
                }
            }
            TimeChart(points: sampler.gpuHistory.points(range), range: range).frame(height: 60)
        } detail: {
            if let g = s.gpu {
                VStack(spacing: 3) {
                    KV("Model", g.name)
                    if let m = g.memoryUsed { KV("Memory in use", Format.bytes(m)) }
                }
                // TODO: ANE utilization and per-process GPU time (IOReport / AGXDeviceUserClient).
            }
        }
    }

    // MARK: Memory

    private func memory(_ s: Snapshot) -> some View {
        ModuleSection("RAM", id: "ram") {
            HStack(spacing: 16) {
                Tachometer(fraction: s.memory?.usedFraction, caption: "used")
                VStack(spacing: 3) {
                    if let m = s.memory {
                        KV("Used", Format.bytes(m.used))
                        KV("Free", Format.bytes(m.free))
                        KV("Swap", Format.bytes(m.swapUsed))
                        KV("Pressure", m.pressure.rawValue,
                           valueColor: m.pressure == .normal ? nil : m.pressure == .warning ? Theme.caution : Theme.redline)
                    }
                }
            }
            TimeChart(points: sampler.memHistory.points(range), range: range).frame(height: 60)
        } detail: {
            if let m = s.memory {
                SubHeader("Breakdown")
                VStack(spacing: 3) {
                    KV("App", Format.bytes(m.app), swatch: Theme.cool)
                    KV("Wired", Format.bytes(m.wired), swatch: Theme.accent)
                    KV("Compressed", Format.bytes(m.compressed), swatch: Theme.caution)
                    KV("Free", Format.bytes(m.free), swatch: Theme.inkFaint)
                    KV("Total", Format.bytes(m.total))
                }
                SubHeader("Top processes")
                ProcessTable(rows: s.processes.byMemory) { Format.bytes($0.residentBytes) }
            }
        }
    }

    // MARK: Disk

    private func disk(_ s: Snapshot) -> some View {
        ModuleSection("Disk", id: "disk") {
            HStack(spacing: 16) {
                Tachometer(fraction: s.disk?.usedFraction, caption: "full")
                VStack(spacing: 3) {
                    if let d = s.disk {
                        KV("Name", d.volumeName)
                        KV("Used", Format.bytes(d.capacity > d.available ? d.capacity - d.available : 0))
                        KV("Free", Format.bytes(d.available))
                    }
                }
            }
            if let d = s.disk {
                HStack(spacing: 10) {
                    VStack(spacing: 3) {
                        KV("Write", "\(Format.rate(d.writeBytesPerSec))/s", swatch: Palette.write)
                        KV("Read", "\(Format.rate(d.readBytesPerSec))/s", swatch: Palette.read)
                    }
                    MirroredSparkline(up: Array(sampler.diskWriteHistory), down: Array(sampler.diskReadHistory))
                        .frame(height: 44)
                }
            }
        } detail: {
            if let d = s.disk {
                SubHeader("Since boot")
                VStack(spacing: 3) {
                    KV("Total read", Format.bytes(d.totalRead))
                    KV("Total written", Format.bytes(d.totalWritten))
                }
                if let ssd = s.sensors.first(where: { $0.key.hasPrefix("TH0") }) {
                    KV("SSD temperature", Format.temp(ssd.value))
                }
                // TODO: SMART health (wear %, power-on hours) via IONVMeSMARTUserClient.
                SubHeader("Top processes")
                ProcessTable(rows: s.processes.byDisk) { "\(Format.rate($0.diskBytesPerSec))/s" }
            }
        }
    }

    // MARK: Sensors

    private func sensors(_ s: Snapshot) -> some View {
        ModuleSection("Sensors", id: "sensors") {
            VStack(spacing: 3) {
                if let t = s.thermal?.cpuTempC { KV("CPU", Format.temp(t)) }
                ForEach(s.thermal?.fans ?? []) { f in KV("Fan \(f.id + 1)", "\(Int(f.rpm)) rpm") }
                if let w = s.thermal?.systemWatts { KV("System power", String(format: "%.1f W", w)) }
                if s.sensors.isEmpty && s.thermal?.cpuTempC == nil {
                    Text("No SMC sensors available").gaugeLabel(11, color: Theme.inkFaint)
                }
            }
        } detail: {
            ForEach(SensorReading.Kind.allCases, id: \.self) { kind in
                let rows = s.sensors.filter { $0.kind == kind }
                if !rows.isEmpty {
                    SubHeader(kind.rawValue.capitalized)
                    VStack(spacing: 3) {
                        ForEach(rows) { r in KV(r.name, Format.sensor(r)) }
                    }
                }
            }
        }
    }

    // MARK: Network

    private func network(_ s: Snapshot) -> some View {
        ModuleSection("Network", id: "network") {
            if let n = s.network {
                HStack(spacing: 10) {
                    VStack(spacing: 3) {
                        KV("Upload", "\(Format.rate(n.bytesOutPerSec))/s", swatch: Palette.write)
                        KV("Download", "\(Format.rate(n.bytesInPerSec))/s", swatch: Palette.read)
                    }
                    MirroredSparkline(up: Array(sampler.netOutHistory), down: Array(sampler.netInHistory))
                        .frame(height: 44)
                }
                KV("Local IP", n.localIP ?? "–")
            } else {
                Text("Sampling…").gaugeLabel(11, color: Theme.inkFaint)
            }
        } detail: {
            if let n = s.network {
                VStack(spacing: 3) {
                    KV("Interface", n.primaryInterface ?? "–")
                    KV("Total received", Format.bytes(n.totalIn))
                    KV("Total sent", Format.bytes(n.totalOut))
                }
                // TODO: public IP (opt-in), latency/jitter pings, per-process traffic (NetworkStatistics).
            }
        }
    }

    // MARK: Battery

    private func battery(_ s: Snapshot) -> some View {
        ModuleSection("Battery", id: "battery") {
            if let b = s.battery {
                HStack(spacing: 16) {
                    Tachometer(fraction: b.level, caption: "charge")
                    VStack(spacing: 3) {
                        KV("Level", Format.percent(b.level))
                        KV("Status", b.isCharging ? "Charging" : b.isPluggedIn ? "Plugged in" : "On battery",
                           valueColor: b.isCharging ? Theme.accent : nil)
                        if let h = b.health { KV("Health", Format.percent(h)) }
                    }
                }
            }
        } detail: {
            if let b = s.battery {
                VStack(spacing: 3) {
                    if let w = b.watts { KV("Power", String(format: "%+.1f W", w)) }
                    if let mins = b.timeRemainingMinutes {
                        KV(b.isCharging ? "Time to full" : "Time left", "\(mins / 60)h \(mins % 60)m")
                    }
                    if let c = b.cycleCount { KV("Cycles", "\(c)") }
                }
            }
        }
    }

    // MARK: Footer

    private var footer: some View {
        HStack {
            Text("Gauge Cluster").gaugeLabel(12, color: Theme.inkFaint)
            Spacer()
            Button { NSApp.terminate(nil) } label: { Text("Quit").gaugeLabel(12) }
                .buttonStyle(.plain)
            SettingsLink {
                Image(systemName: "gearshape.fill").font(.system(size: 14)).foregroundStyle(Theme.accent)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 16).padding(.vertical, 10)
    }

    private var rule: some View {
        Rectangle().fill(Theme.hairline).frame(height: 1)
    }

    private func thermalLabel(_ state: ProcessInfo.ThermalState?) -> String {
        switch state {
        case .nominal: "Nominal"
        case .fair: "Fair"
        case .serious: "Serious"
        case .critical: "Critical"
        default: "—"
        }
    }
}
