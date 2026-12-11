import SwiftUI
import AppKit

/// The combined dashboard: every module on one scrolling panel. Each module
/// shows a compact summary and expands in place to the full detail view
/// (history, breakdowns, top processes), so nothing needs a separate popover.
struct PopoverView: View {
    @Environment(Sampler.self) private var sampler

    var body: some View {
        let s = sampler.latest
        VStack(spacing: 0) {
            header
            Divider()
            ScrollView {
                VStack(alignment: .leading, spacing: 4) {
                    cpu(s); Divider()
                    gpu(s); Divider()
                    memory(s); Divider()
                    disk(s); Divider()
                    sensors(s); Divider()
                    network(s)
                    if s.battery != nil { Divider(); battery(s) }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 6)
            }
            Divider()
            footer
        }
        .frame(width: 340)
        .frame(maxHeight: (NSScreen.main?.visibleFrame.height ?? 900) - 40)
    }

    private var header: some View {
        HStack {
            Text("Gauge Cluster").font(.title3.weight(.semibold))
            Spacer()
            let state = sampler.latest.thermal?.state
            Label(thermalLabel(state), systemImage: "thermometer.medium")
                .font(.caption)
                .foregroundStyle(state == .critical ? .red : state == .serious ? .orange : .secondary)
        }
        .padding(.horizontal, 14).padding(.vertical, 10)
    }

    // MARK: CPU

    private func cpu(_ s: Snapshot) -> some View {
        ModuleSection("CPU", id: "cpu") {
            HStack(spacing: 16) {
                RingGauge(fraction: s.cpu?.total)
                VStack(spacing: 3) {
                    KV("Usage", s.cpu.map { Format.percent($0.total) } ?? "–")
                    KV("Idle", s.cpu.map { Format.percent($0.idle) } ?? "–")
                    if let e = s.cpu?.efficiency { KV("E-cores", Format.percent(e), swatch: Palette.efficiency) }
                    if let p = s.cpu?.performance { KV("P-cores", Format.percent(p), swatch: Palette.performance) }
                }
            }
            if let c = s.cpu {
                CoreBars(values: c.perCore, efficiencyCount: c.efficiencyCoreCount).frame(height: 30)
            }
        } detail: {
            if let c = s.cpu {
                VStack(spacing: 3) {
                    if let t = s.thermal?.cpuTempC { KV("Temperature", Format.temp(t)) }
                    KV("Uptime", Format.duration(c.uptime))
                }
                SubHeader("Usage history")
                Sparkline(values: Array(sampler.cpuHistory)).frame(height: 60)
                SubHeader("Details")
                VStack(spacing: 3) {
                    KV("System", Format.percent(c.system), swatch: .red)
                    KV("User", Format.percent(c.user), swatch: .blue)
                    KV("Idle", Format.percent(c.idle), swatch: .gray)
                }
                SubHeader("Average load")
                HStack {
                    ForEach(0..<min(3, c.loadAverage.count), id: \.self) { i in
                        VStack {
                            Text(["1 min", "5 min", "15 min"][i]).font(.caption).foregroundStyle(.secondary)
                            Text(String(format: "%.2f", c.loadAverage[i])).font(.title3.monospacedDigit())
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
                // TODO: per-cluster frequency via IOReport ("CPU Stats" / "CPU Core Performance States").
                SubHeader("Top processes")
                ProcessTable(rows: s.processes.byCPU) { String(format: "%.1f%%", $0.cpu * 100) }
            }
        }
    }

    // MARK: GPU

    private func gpu(_ s: Snapshot) -> some View {
        ModuleSection("GPU", id: "gpu") {
            HStack(spacing: 16) {
                RingGauge(fraction: s.gpu?.utilization)
                VStack(spacing: 3) {
                    KV("Usage", s.gpu.map { Format.percent($0.utilization) } ?? "–")
                    if let r = s.gpu?.rendererUtilization { KV("Renderer", Format.percent(r)) }
                    if let t = s.gpu?.tilerUtilization { KV("Tiler", Format.percent(t)) }
                }
            }
        } detail: {
            if let g = s.gpu {
                VStack(spacing: 3) {
                    KV("Model", g.name)
                    if let m = g.memoryUsed { KV("Memory in use", Format.bytes(m)) }
                }
                SubHeader("Usage history")
                Sparkline(values: Array(sampler.gpuHistory), tint: .teal).frame(height: 50)
                // TODO: ANE utilization and per-process GPU time (IOReport / AGXDeviceUserClient).
            }
        }
    }

    // MARK: Memory

    private func memory(_ s: Snapshot) -> some View {
        ModuleSection("RAM", id: "ram") {
            HStack(spacing: 16) {
                RingGauge(fraction: s.memory?.usedFraction, tint: .purple)
                VStack(spacing: 3) {
                    if let m = s.memory {
                        KV("Used", Format.bytes(m.used))
                        KV("Free", Format.bytes(m.free))
                        KV("Swap", Format.bytes(m.swapUsed))
                        KV("Pressure", m.pressure.rawValue,
                           valueColor: m.pressure == .normal ? nil : m.pressure == .warning ? .orange : .red)
                    }
                }
            }
        } detail: {
            if let m = s.memory {
                SubHeader("Breakdown")
                VStack(spacing: 3) {
                    KV("App", Format.bytes(m.app), swatch: .blue)
                    KV("Wired", Format.bytes(m.wired), swatch: .orange)
                    KV("Compressed", Format.bytes(m.compressed), swatch: .pink)
                    KV("Free", Format.bytes(m.free), swatch: .gray)
                    KV("Total", Format.bytes(m.total))
                }
                SubHeader("Usage history")
                Sparkline(values: Array(sampler.memHistory), tint: .purple).frame(height: 50)
                SubHeader("Top processes")
                ProcessTable(rows: s.processes.byMemory) { Format.bytes($0.residentBytes) }
            }
        }
    }

    // MARK: Disk

    private func disk(_ s: Snapshot) -> some View {
        ModuleSection("Disk", id: "disk") {
            HStack(spacing: 16) {
                RingGauge(fraction: s.disk?.usedFraction, tint: .blue)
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
                    Text("No SMC sensors available").font(.caption).foregroundStyle(.tertiary)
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
                Text("Sampling…").font(.caption).foregroundStyle(.tertiary)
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
                    RingGauge(fraction: b.level, tint: .green)
                    VStack(spacing: 3) {
                        KV("Level", Format.percent(b.level))
                        KV("Status", b.isCharging ? "Charging" : b.isPluggedIn ? "Plugged in" : "On battery",
                           valueColor: b.isCharging ? .green : nil)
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
            SettingsLink { Text("Settings…") }
            Spacer()
            Button("Quit") { NSApp.terminate(nil) }
        }
        .buttonStyle(.borderless)
        .font(.caption)
        .padding(.horizontal, 14).padding(.vertical, 8)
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
