import Foundation
import IOKit

/// GPU utilization from the IOAccelerator "PerformanceStatistics" dictionary.
/// Works on Apple Silicon and most Intel/AMD GPUs without private APIs.
final class GPUReader {
    func read() -> GPUStats? {
        var iterator: io_iterator_t = 0
        guard IOServiceGetMatchingServices(kIOMainPortDefault,
                                           IOServiceMatching("IOAccelerator"),
                                           &iterator) == KERN_SUCCESS else { return nil }
        defer { IOObjectRelease(iterator) }

        var best: GPUStats?
        while case let service = IOIteratorNext(iterator), service != 0 {
            defer { IOObjectRelease(service) }
            var props: Unmanaged<CFMutableDictionary>?
            guard IORegistryEntryCreateCFProperties(service, &props, kCFAllocatorDefault, 0) == KERN_SUCCESS,
                  let dict = props?.takeRetainedValue() as? [String: Any],
                  let perf = dict["PerformanceStatistics"] as? [String: Any] else { continue }
            let pct = (perf["Device Utilization %"] as? NSNumber)
                ?? (perf["GPU Activity(%)"] as? NSNumber)
            guard let pct else { continue }
            let name = (dict["model"] as? String)
                ?? (dict["IOClass"] as? String) ?? "GPU"
            let stats = GPUStats(
                utilization: pct.doubleValue / 100, name: name,
                memoryUsed: (perf["In use system memory"] as? NSNumber)?.uint64Value
                    ?? (perf["vramUsedBytes"] as? NSNumber)?.uint64Value,
                rendererUtilization: (perf["Renderer Utilization %"] as? NSNumber).map { $0.doubleValue / 100 },
                tilerUtilization: (perf["Tiler Utilization %"] as? NSNumber).map { $0.doubleValue / 100 })
            // With multiple GPUs (e.g. Intel + AMD), report the busiest one.
            if stats.utilization >= (best?.utilization ?? -1) { best = stats }
        }
        return best
    }
}
