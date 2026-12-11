import Foundation
import IOKit
import IOKit.ps

/// Battery level/state from IOPowerSources, plus wattage, cycles and health
/// from the AppleSmartBattery registry entry.
final class BatteryReader {
    func read() -> BatteryStats? {
        guard let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let list = IOPSCopyPowerSourcesList(info)?.takeRetainedValue() as? [CFTypeRef] else { return nil }
        for source in list {
            guard let desc = IOPSGetPowerSourceDescription(info, source)?.takeUnretainedValue() as? [String: Any],
                  (desc[kIOPSTypeKey] as? String) == kIOPSInternalBatteryType else { continue }
            let current = desc[kIOPSCurrentCapacityKey] as? Int ?? 0
            let max = desc[kIOPSMaxCapacityKey] as? Int ?? 100
            let charging = desc[kIOPSIsChargingKey] as? Bool ?? false
            let plugged = (desc[kIOPSPowerSourceStateKey] as? String) == kIOPSACPowerValue
            let ttl = charging ? desc[kIOPSTimeToFullChargeKey] as? Int : desc[kIOPSTimeToEmptyKey] as? Int

            var stats = BatteryStats(level: max > 0 ? Double(current) / Double(max) : 0,
                                     isCharging: charging, isPluggedIn: plugged,
                                     timeRemainingMinutes: (ttl ?? -1) > 0 ? ttl : nil)
            addSmartBatteryDetails(to: &stats)
            return stats
        }
        return nil
    }

    private func addSmartBatteryDetails(to stats: inout BatteryStats) {
        let service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("AppleSmartBattery"))
        guard service != 0 else { return }
        defer { IOObjectRelease(service) }
        var props: Unmanaged<CFMutableDictionary>?
        guard IORegistryEntryCreateCFProperties(service, &props, kCFAllocatorDefault, 0) == KERN_SUCCESS,
              let d = props?.takeRetainedValue() as? [String: Any] else { return }

        stats.cycleCount = d["CycleCount"] as? Int
        if let voltage = (d["Voltage"] as? NSNumber)?.doubleValue,
           let amperage = (d["InstantAmperage"] as? NSNumber ?? d["Amperage"] as? NSNumber)?.int64Value {
            // Amperage is a signed mA value; voltage is mV.
            stats.watts = voltage / 1000 * Double(amperage) / 1000
        }
        let rawMax = (d["AppleRawMaxCapacity"] as? NSNumber ?? d["MaxCapacity"] as? NSNumber)?.doubleValue
        if let rawMax, let design = (d["DesignCapacity"] as? NSNumber)?.doubleValue, design > 0 {
            stats.health = rawMax / design
        }
    }
}
