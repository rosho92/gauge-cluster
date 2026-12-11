import Foundation

/// Discovers every temperature, voltage, current and power sensor the SMC
/// exposes, instead of relying on a hard-coded per-model table. Keys follow
/// Apple's convention: first letter T/V/I/P = temp/volts/amps/watts.
final class SensorReader {
    private let smc = SMC()
    private lazy var keys: [(String, SensorReading.Kind)] = discover()

    func read() -> [SensorReading] {
        guard let smc else { return [] }
        return keys.compactMap { key, kind in
            guard let v = smc.double(key), plausible(v, kind) else { return nil }
            return SensorReading(key: key, name: SensorNames.label(for: key, kind: kind), kind: kind, value: v)
        }
    }

    private func discover() -> [(String, SensorReading.Kind)] {
        guard let smc else { return [] }
        return smc.allKeys().compactMap { key in
            let kind: SensorReading.Kind? = switch key.first {
            case "T": .temperature
            case "V": .voltage
            case "I": .current
            case "P": .power
            default: nil
            }
            guard let kind, let v = smc.double(key), plausible(v, kind) else { return nil }
            return (key, kind)
        }
    }

    private func plausible(_ v: Double, _ kind: SensorReading.Kind) -> Bool {
        guard v.isFinite else { return false }
        switch kind {
        case .temperature: return v > 5 && v < 130
        case .voltage: return v > 0.05 && v < 30
        case .current: return v > 0.001 && v < 50
        case .power: return v > 0.01 && v < 500
        }
    }
}

/// Human labels for well-known keys; unknown keys fall back to the raw code.
/// TODO: grow this table per chip (M1–M4, Intel) and validate on hardware.
enum SensorNames {
    private static let known: [String: String] = [
        "TB1T": "Battery 1", "TB2T": "Battery 2", "TB0T": "Battery",
        "TC0P": "CPU Proximity", "TG0P": "GPU Proximity", "Ts0P": "Palm Rest",
        "TW0P": "Airport", "TH0x": "SSD", "TH0a": "SSD A", "TH0b": "SSD B",
        "VD0R": "DC In", "ID0R": "DC In", "PDTR": "DC In",
        "PSTR": "System Total", "PPBR": "Battery", "PCPC": "CPU Package",
        "PCPT": "CPU Total", "PG0R": "GPU", "VP0R": "12V Rail", "IP0R": "12V Rail",
    ]

    static func label(for key: String, kind: SensorReading.Kind) -> String {
        if let name = known[key] { return name }
        switch (kind, key.dropFirst().first) {
        case (.temperature, "p"), (.temperature, "C"): return "CPU \(key)"
        case (.temperature, "e"): return "CPU E-cluster \(key)"
        case (.temperature, "g"), (.temperature, "G"): return "GPU \(key)"
        default: return key
        }
    }
}
