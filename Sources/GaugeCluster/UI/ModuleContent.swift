import SwiftUI

/// The modules the dashboard can show, in display order.
enum Module: String, CaseIterable, Identifiable {
    case cpu, gpu, ram, disk, sensors, network, battery
    var id: String { rawValue }

    var title: String {
        switch self {
        case .cpu: "CPU"
        case .gpu: "GPU"
        case .ram: "RAM"
        case .disk: "Disk"
        case .sensors: "Sensors"
        case .network: "Network"
        case .battery: "Battery"
        }
    }

    /// Short tracked label for the cluster's trip-computer tabs.
    var tab: String {
        switch self {
        case .network: "NET"
        case .battery: "BATT"
        default: title.uppercased()
        }
    }
}

/// One module's content, shared by both layouts. `summary` is the always-
/// visible part, `detail` the full breakdown (history, top processes).
/// The classic layout wraps them in an expandable card; the cluster layout
/// shows both in its trip computer.
struct ModuleContent: View {
    enum Part { case summary, detail }

    let module: Module
    let part: Part
    /// The classic layout leads each module with a small tach. The cluster
    /// already has big dials, so it hides them.
    var showGauge = true

    @Environment(Sampler.self) private var sampler
    @AppStorage("history.range") private var range: HistoryRange = .fiveMinutes

    var body: some View {
        let s = sampler.latest
        switch (module, part) {
        case (.cpu, .summary): cpuSummary(s)
        case (.cpu, .detail): cpuDetail(s)
        case (.gpu, .summary): gpuSummary(s)
        case (.gpu, .detail): gpuDetail(s)
        case (.ram, .summary): memorySummary(s)
        case (.ram, .detail): memoryDetail(s)
        case (.disk, .summary): diskSummary(s)
        case (.disk, .detail): diskDetail(s)
        case (.sensors, .summary): sensorsSummary(s)
        case (.sensors, .detail): sensorsDetail(s)
        case (.network, .summary): networkSummary(s)
        case (.network, .detail): networkDetail(s)
        case (.battery, .summary): batterySummary(s)
        case (.battery, .detail): batteryDetail(s)
        }
    }

    /// Optional tach on the left, key/value rows filling the rest.
    @ViewBuilder
    private func gaugeRow<Rows: View>(_ fraction: Double?, caption: String, @ViewBuilder rows: () -> Rows) -> some View {
        HStack(spacing: 16) {
            if showGauge { Tachometer(fraction: fraction, caption: caption) }
            VStack(spacing: 3) { rows() }
        }
    }

    // MARK: CPU

    @ViewBuilder private func cpuSummary(_ s: Snapshot) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            gaugeRow(s.cpu?.total, caption: "load") {
                KV("Usage", s.cpu.map { Format.percent($0.total) } ?? "–")
                KV("Idle", s.cpu.map { Format.percent($0.idle) } ?? "–")
                if let e = s.cpu?.efficiency { KV("E-cores", Format.percent(e), swatch: Palette.efficiency) }
                if let p = s.cpu?.performance { KV("P-cores", Format.percent(p), swatch: Palette.performance) }
            }
            TimeChart(points: sampler.cpuHistory.points(range), range: range).frame(height: 70)
            if let c = s.cpu {
                CoreBars(values: c.perCore, efficiencyCount: c.efficiencyCoreCount).frame(height: 30)
            }
        }
    }

    @ViewBuilder private func cpuDetail(_ s: Snapshot) -> some View {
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

    // MARK: GPU

    @ViewBuilder private func gpuSummary(_ s: Snapshot) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            gaugeRow(s.gpu?.utilization, caption: "util") {
                KV("Usage", s.gpu.map { Format.percent($0.utilization) } ?? "–")
                if let r = s.gpu?.rendererUtilization { KV("Renderer", Format.percent(r)) }
                if let t = s.gpu?.tilerUtilization { KV("Tiler", Format.percent(t)) }
            }
            TimeChart(points: sampler.gpuHistory.points(range), range: range).frame(height: 60)
        }
    }

    @ViewBuilder private func gpuDetail(_ s: Snapshot) -> some View {
        if let g = s.gpu {
            VStack(spacing: 3) {
                KV("Model", g.name)
                if let m = g.memoryUsed { KV("Memory in use", Format.bytes(m)) }
            }
            // TODO: ANE utilization and per-process GPU time (IOReport / AGXDeviceUserClient).
        }
    }

    // MARK: Memory

    @ViewBuilder private func memorySummary(_ s: Snapshot) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            gaugeRow(s.memory?.usedFraction, caption: "used") {
                if let m = s.memory {
                    KV("Used", Format.bytes(m.used))
                    KV("Free", Format.bytes(m.free))
                    KV("Swap", Format.bytes(m.swapUsed))
                    KV("Pressure", m.pressure.rawValue,
                       valueColor: m.pressure == .normal ? nil : m.pressure == .warning ? Theme.caution : Theme.redline)
                }
            }
            TimeChart(points: sampler.memHistory.points(range), range: range).frame(height: 60)
        }
    }

    @ViewBuilder private func memoryDetail(_ s: Snapshot) -> some View {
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

    // MARK: Disk

    @ViewBuilder private func diskSummary(_ s: Snapshot) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            gaugeRow(s.disk?.usedFraction, caption: "full") {
                if let d = s.disk {
                    KV("Name", d.volumeName)
                    KV("Used", Format.bytes(d.capacity > d.available ? d.capacity - d.available : 0))
                    KV("Free", Format.bytes(d.available))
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
        }
    }

    @ViewBuilder private func diskDetail(_ s: Snapshot) -> some View {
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

    // MARK: Sensors

    @ViewBuilder private func sensorsSummary(_ s: Snapshot) -> some View {
        VStack(spacing: 3) {
            if let t = s.thermal?.cpuTempC { KV("CPU", Format.temp(t)) }
            ForEach(s.thermal?.fans ?? []) { f in KV("Fan \(f.id + 1)", "\(Int(f.rpm)) rpm") }
            if let w = s.thermal?.systemWatts { KV("System power", String(format: "%.1f W", w)) }
            if s.sensors.isEmpty && s.thermal?.cpuTempC == nil {
                Text("No SMC sensors available").gaugeLabel(11, color: Theme.inkFaint)
            }
        }
    }

    @ViewBuilder private func sensorsDetail(_ s: Snapshot) -> some View {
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

    // MARK: Network

    @ViewBuilder private func networkSummary(_ s: Snapshot) -> some View {
        VStack(alignment: .leading, spacing: 10) {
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
        }
    }

    @ViewBuilder private func networkDetail(_ s: Snapshot) -> some View {
        if let n = s.network {
            VStack(spacing: 3) {
                KV("Interface", n.primaryInterface ?? "–")
                KV("Total received", Format.bytes(n.totalIn))
                KV("Total sent", Format.bytes(n.totalOut))
            }
            // TODO: public IP (opt-in), latency/jitter pings, per-process traffic (NetworkStatistics).
        }
    }

    // MARK: Battery

    @ViewBuilder private func batterySummary(_ s: Snapshot) -> some View {
        if let b = s.battery {
            gaugeRow(b.level, caption: "charge") {
                KV("Level", Format.percent(b.level))
                KV("Status", b.isCharging ? "Charging" : b.isPluggedIn ? "Plugged in" : "On battery",
                   valueColor: b.isCharging ? Theme.accent : nil)
                if let h = b.health { KV("Health", Format.percent(h)) }
            }
        } else {
            Text("No battery").gaugeLabel(11, color: Theme.inkFaint)
        }
    }

    @ViewBuilder private func batteryDetail(_ s: Snapshot) -> some View {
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
