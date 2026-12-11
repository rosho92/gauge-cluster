import Darwin
import Foundation

/// Per-process CPU, memory footprint and disk I/O from `proc_pid_rusage`,
/// turned into rates by diffing consecutive samples.
/// Without root only the current user's processes are readable, which covers
/// the apps people actually care about. Root-owned daemons are skipped.
final class ProcessReader {
    private struct Sample { var cpu: UInt64; var diskIO: UInt64 }
    private var previous: [pid_t: Sample] = [:]
    private var lastSample: UInt64 = 0
    private var names: [pid_t: String] = [:]
    private let timebase: Double = {
        var tb = mach_timebase_info_data_t()
        mach_timebase_info(&tb)
        return Double(tb.numer) / Double(tb.denom)
    }()

    func read(limit: Int) -> ProcessTables {
        let capacity = Int(proc_listallpids(nil, 0)) + 64
        var pids = [pid_t](repeating: 0, count: capacity)
        let n = Int(proc_listallpids(&pids, Int32(capacity * MemoryLayout<pid_t>.size)))
        guard n > 0 else { return ProcessTables() }

        let now = mach_absolute_time()
        let elapsedNs = lastSample == 0 ? 0 : Double(now - lastSample) * timebase
        var current: [pid_t: Sample] = [:]
        var all: [ProcessUsage] = []

        for pid in pids.prefix(n) where pid > 0 {
            var ri = rusage_info_v4()
            let ok = withUnsafeMutablePointer(to: &ri) { ptr in
                ptr.withMemoryRebound(to: rusage_info_t?.self, capacity: 1) {
                    proc_pid_rusage(pid, RUSAGE_INFO_V4, $0)
                }
            } == 0
            guard ok else { continue }

            // ri_*_time are mach time units (ticks on Apple Silicon, ns on Intel).
            let sample = Sample(cpu: ri.ri_user_time + ri.ri_system_time,
                                diskIO: ri.ri_diskio_bytesread + ri.ri_diskio_byteswritten)
            current[pid] = sample

            var usage = ProcessUsage(pid: pid, name: name(of: pid), cpu: 0,
                                     residentBytes: ri.ri_phys_footprint)
            if elapsedNs > 0, let before = previous[pid] {
                if sample.cpu >= before.cpu {
                    usage.cpu = Double(sample.cpu - before.cpu) * timebase / elapsedNs
                }
                if sample.diskIO >= before.diskIO {
                    usage.diskBytesPerSec = Double(sample.diskIO - before.diskIO) / (elapsedNs / 1e9)
                }
            }
            all.append(usage)
        }

        names = names.filter { current[$0.key] != nil }   // forget exited PIDs
        previous = current
        lastSample = now

        func top(_ key: (ProcessUsage) -> Double) -> [ProcessUsage] {
            Array(all.filter { key($0) > 0 }.sorted { key($0) > key($1) }.prefix(limit))
        }
        return ProcessTables(byCPU: top { $0.cpu },
                             byMemory: top { Double($0.residentBytes) },
                             byDisk: top { $0.diskBytesPerSec })
    }

    private func name(of pid: pid_t) -> String {
        if let cached = names[pid] { return cached }
        var buffer = [CChar](repeating: 0, count: 256)
        proc_name(pid, &buffer, UInt32(buffer.count))
        var s = String(cString: buffer)
        if s.isEmpty { s = "pid \(pid)" }
        names[pid] = s
        return s
    }
}
