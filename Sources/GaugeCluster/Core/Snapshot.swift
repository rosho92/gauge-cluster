import Foundation

/// One sampling tick across every sensor. Optional fields are nil when the
/// hardware or OS doesn't expose that metric (e.g. no battery on a Mac mini).
struct Snapshot: Sendable {
    var timestamp = Date()
    var cpu: CPUStats?
    var memory: MemoryStats?
    var gpu: GPUStats?
    var network: NetworkStats?
    var disk: DiskStats?
    var battery: BatteryStats?
    var thermal: ThermalStats?
    var sensors: [SensorReading] = []
    var processes = ProcessTables()
}

struct ProcessTables: Sendable {
    var byCPU: [ProcessUsage] = []
    var byMemory: [ProcessUsage] = []
    var byDisk: [ProcessUsage] = []
}

struct CPUStats: Sendable {
    var total: Double          // 0...1
    var user: Double
    var system: Double
    var idle: Double { max(0, 1 - total) }
    var perCore: [Double]
    var efficiencyCoreCount: Int   // E-cores come first in the per-core list on Apple Silicon
    var efficiency: Double?        // nil on Intel
    var performance: Double?
    var loadAverage: [Double]      // 1, 5, 15 min
    var uptime: TimeInterval
}

struct MemoryStats: Sendable {
    var total: UInt64
    var used: UInt64
    var wired: UInt64
    var compressed: UInt64
    var app: UInt64
    var swapUsed: UInt64
    var pressureLevel: Int     // kern.memorystatus_level: % of memory available
    var pressure: MemoryPressure
    var free: UInt64 { total > used ? total - used : 0 }
    var usedFraction: Double { total == 0 ? 0 : Double(used) / Double(total) }
}

enum MemoryPressure: String, Sendable { case normal, warning, critical }

struct GPUStats: Sendable {
    var utilization: Double    // 0...1
    var name: String
    var memoryUsed: UInt64?    // "In use system memory" (unified memory on Apple Silicon)
    var rendererUtilization: Double?
    var tilerUtilization: Double?
}

struct NetworkStats: Sendable {
    var bytesInPerSec: Double
    var bytesOutPerSec: Double
    var primaryInterface: String?
    var localIP: String?
    var totalIn: UInt64          // since interface came up
    var totalOut: UInt64
}

struct DiskStats: Sendable {
    var volumeName: String
    var capacity: UInt64
    var available: UInt64
    var readBytesPerSec: Double
    var writeBytesPerSec: Double
    var totalRead: UInt64        // since boot
    var totalWritten: UInt64
    var usedFraction: Double { capacity == 0 ? 0 : 1 - Double(available) / Double(capacity) }
}

struct BatteryStats: Sendable {
    var level: Double          // 0...1
    var isCharging: Bool
    var isPluggedIn: Bool
    var timeRemainingMinutes: Int?
    var watts: Double?         // + charging, - discharging
    var cycleCount: Int?
    var health: Double?        // max capacity / design capacity
}

struct ThermalStats: Sendable {
    var state: ProcessInfo.ThermalState
    var cpuTempC: Double?
    var fans: [FanReading]
    var systemWatts: Double?
}

struct FanReading: Sendable, Identifiable {
    var id: Int
    var rpm: Double
    var minRPM: Double
    var maxRPM: Double
}

/// One raw SMC sensor, discovered by enumerating every key on the machine.
struct SensorReading: Sendable, Identifiable {
    enum Kind: String, Sendable, CaseIterable { case temperature, voltage, current, power }
    var id: String { key }
    var key: String
    var name: String
    var kind: Kind
    var value: Double
}

struct ProcessUsage: Sendable, Identifiable {
    var id: pid_t { pid }
    var pid: pid_t
    var name: String
    var cpu: Double            // fraction of one core, can exceed 1
    var residentBytes: UInt64
    var diskBytesPerSec: Double = 0
}
