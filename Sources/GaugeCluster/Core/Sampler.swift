import Foundation
import Observation

/// Owns every sensor reader, ticks them on a timer and keeps history.
///
/// Sampling runs on a background actor so the menu bar never stutters; the
/// observable state is published back on the main actor.
@MainActor
@Observable
final class Sampler {
    private(set) var latest = Snapshot()
    private(set) var cpuHistory = MetricHistory()
    private(set) var memHistory = MetricHistory()
    private(set) var gpuHistory = MetricHistory()
    private(set) var netInHistory = RingBuffer<Double>(capacity: 120)
    private(set) var netOutHistory = RingBuffer<Double>(capacity: 120)
    private(set) var diskReadHistory = RingBuffer<Double>(capacity: 120)
    private(set) var diskWriteHistory = RingBuffer<Double>(capacity: 120)

    /// Seconds between samples. Slowed down automatically on battery.
    var interval: TimeInterval = 1.0 { didSet { restart() } }

    private let engine = SamplingEngine()
    private var task: Task<Void, Never>?

    init() { restart() }

    private func restart() {
        task?.cancel()
        let engine = engine
        task = Task { [weak self] in
            while !Task.isCancelled {
                let snap = await engine.sample()
                guard let self else { return }
                self.ingest(snap)
                let wait = self.effectiveInterval
                try? await Task.sleep(for: .seconds(wait))
            }
        }
    }

    private var effectiveInterval: TimeInterval {
        if let b = latest.battery, !b.isPluggedIn { return max(interval, 2.0) }
        return interval
    }

    private func ingest(_ snap: Snapshot) {
        latest = snap
        if let c = snap.cpu { cpuHistory.append(c.total, at: snap.timestamp) }
        if let m = snap.memory { memHistory.append(m.usedFraction, at: snap.timestamp) }
        if let g = snap.gpu { gpuHistory.append(g.utilization, at: snap.timestamp) }
        if let n = snap.network {
            netInHistory.append(n.bytesInPerSec)
            netOutHistory.append(n.bytesOutPerSec)
        }
        if let d = snap.disk {
            diskReadHistory.append(d.readBytesPerSec)
            diskWriteHistory.append(d.writeBytesPerSec)
        }
    }
}

/// Holds the stateful readers (most compute deltas between ticks).
actor SamplingEngine {
    private let cpu = CPUReader()
    private let memory = MemoryReader()
    private let gpu = GPUReader()
    private let network = NetworkReader()
    private let disk = DiskReader()
    private let battery = BatteryReader()
    private let thermal = ThermalReader()
    private let processes = ProcessReader()
    private let sensors = SensorReader()
    private var tick = 0
    private var lastSensors: [SensorReading] = []

    func sample() -> Snapshot {
        var s = Snapshot()
        s.cpu = cpu.read()
        s.memory = memory.read()
        s.gpu = gpu.read()
        s.network = network.read()
        s.disk = disk.read()
        s.battery = battery.read()
        s.thermal = thermal.read()
        s.processes = processes.read(limit: 8)
        // Full SMC sweep is the most expensive read; every 5th tick is plenty.
        if tick % 5 == 0 { lastSensors = sensors.read() }
        s.sensors = lastSensors
        tick += 1
        return s
    }
}
