import Foundation
import IOKit

/// Boot volume capacity plus aggregate read/write throughput from
/// IOBlockStorageDriver statistics.
final class DiskReader {
    private var previous: (read: UInt64, write: UInt64, at: Date)?

    func read() -> DiskStats? {
        let root = URL(fileURLWithPath: "/")
        let values = try? root.resourceValues(forKeys: [.volumeTotalCapacityKey, .volumeNameKey,
                                                        .volumeAvailableCapacityForImportantUsageKey])
        let capacity = UInt64(values?.volumeTotalCapacity ?? 0)
        let available = UInt64(values?.volumeAvailableCapacityForImportantUsage ?? 0)

        let (r, w) = ioTotals()
        let now = Date()
        var readRate = 0.0, writeRate = 0.0
        if let prev = previous {
            let dt = now.timeIntervalSince(prev.at)
            if dt > 0 {
                readRate = Double(r >= prev.read ? r - prev.read : 0) / dt
                writeRate = Double(w >= prev.write ? w - prev.write : 0) / dt
            }
        }
        previous = (r, w, now)
        return DiskStats(volumeName: values?.volumeName ?? "Macintosh HD",
                         capacity: capacity, available: available,
                         readBytesPerSec: readRate, writeBytesPerSec: writeRate,
                         totalRead: r, totalWritten: w)
    }

    private func ioTotals() -> (UInt64, UInt64) {
        var iterator: io_iterator_t = 0
        guard IOServiceGetMatchingServices(kIOMainPortDefault,
                                           IOServiceMatching("IOBlockStorageDriver"),
                                           &iterator) == KERN_SUCCESS else { return (0, 0) }
        defer { IOObjectRelease(iterator) }
        var read: UInt64 = 0, write: UInt64 = 0
        while case let service = IOIteratorNext(iterator), service != 0 {
            defer { IOObjectRelease(service) }
            guard let stats = IORegistryEntryCreateCFProperty(service, "Statistics" as CFString,
                                                              kCFAllocatorDefault, 0)?
                    .takeRetainedValue() as? [String: Any] else { continue }
            read += (stats["Bytes (Read)"] as? NSNumber)?.uint64Value ?? 0
            write += (stats["Bytes (Write)"] as? NSNumber)?.uint64Value ?? 0
        }
        return (read, write)
    }
}
