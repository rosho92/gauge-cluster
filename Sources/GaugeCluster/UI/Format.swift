import Foundation

enum Format {
    static func percent(_ v: Double) -> String { "\(Int((v * 100).rounded()))%" }

    static func bytes(_ v: UInt64) -> String {
        ByteCountFormatter.string(fromByteCount: Int64(clamping: v), countStyle: .memory)
    }

    /// Compact rate for tight spaces: "1.2M", "830K", "0".
    static func rate(_ bytesPerSec: Double) -> String {
        switch bytesPerSec {
        case ..<1_000: return "\(Int(bytesPerSec))B"
        case ..<1_000_000: return String(format: "%.0fK", bytesPerSec / 1_000)
        case ..<1_000_000_000: return String(format: "%.1fM", bytesPerSec / 1_000_000)
        default: return String(format: "%.2fG", bytesPerSec / 1_000_000_000)
        }
    }

    /// Locale-aware: °F in the US, °C elsewhere.
    static func temp(_ c: Double) -> String {
        let f = MeasurementFormatter()
        f.unitOptions = .naturalScale
        f.numberFormatter.maximumFractionDigits = 0
        return f.string(from: Measurement(value: c, unit: UnitTemperature.celsius))
    }

    static func sensor(_ r: SensorReading) -> String {
        switch r.kind {
        case .temperature: return temp(r.value)
        case .voltage: return String(format: "%.3f V", r.value)
        case .current: return String(format: "%.3f A", r.value)
        case .power: return String(format: "%.2f W", r.value)
        }
    }

    static func duration(_ t: TimeInterval) -> String {
        let f = DateComponentsFormatter()
        f.allowedUnits = [.day, .hour, .minute]
        f.unitsStyle = .full
        f.maximumUnitCount = 2
        return f.string(from: t) ?? "–"
    }
}
