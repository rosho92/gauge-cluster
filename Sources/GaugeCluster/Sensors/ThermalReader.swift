import Foundation

/// Thermal state (public API) plus SMC fans, CPU temperature and system power.
final class ThermalReader {
    private let smc = SMC()

    /// Candidate CPU temperature keys. Apple Silicon keys differ per chip
    /// generation; we average whichever ones report sane values.
    /// TODO: build a per-chip key table (M1/M2/M3/M4) and validate on hardware.
    private let cpuTempKeys = [
        "TC0P", "TC0D", "TC0E", "TC0F",                 // Intel
        "Tp09", "Tp0T", "Tp01", "Tp05", "Tp0D", "Tp0H",  // Apple Silicon (M1/M2)
        "Tp0L", "Tp0P", "Tp0X", "Tp0b",
        "Te05", "Te0L", "Te0P", "Te0S",                  // M3/M4 efficiency/perf clusters
    ]

    func read() -> ThermalStats {
        var stats = ThermalStats(state: ProcessInfo.processInfo.thermalState, cpuTempC: nil, fans: [])
        guard let smc else { return stats }

        let temps = cpuTempKeys.compactMap { smc.double($0) }.filter { $0 > 5 && $0 < 125 }
        if !temps.isEmpty { stats.cpuTempC = temps.reduce(0, +) / Double(temps.count) }

        let fanCount = Int(smc.double("FNum") ?? 0)
        stats.fans = (0..<fanCount).compactMap { i in
            guard let rpm = smc.double("F\(i)Ac") else { return nil }
            return FanReading(id: i, rpm: rpm,
                              minRPM: smc.double("F\(i)Mn") ?? 0,
                              maxRPM: smc.double("F\(i)Mx") ?? 0)
        }
        stats.systemWatts = smc.double("PSTR")
        return stats
    }
}
