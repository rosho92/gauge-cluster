import Darwin
import Foundation

/// Per-core CPU load from Mach `host_processor_info` tick counters.
final class CPUReader {
    private var previous: [[UInt32]] = []   // per core: [user, system, idle, nice]
    /// hw.perflevel1 is the efficiency cluster on Apple Silicon; absent on Intel.
    private let efficiencyCores = CPUReader.sysctlInt("hw.perflevel1.logicalcpu") ?? 0
    private let bootTime: Date? = {
        var tv = timeval()
        var size = MemoryLayout<timeval>.size
        guard sysctlbyname("kern.boottime", &tv, &size, nil, 0) == 0 else { return nil }
        return Date(timeIntervalSince1970: TimeInterval(tv.tv_sec))
    }()

    func read() -> CPUStats? {
        var cpuCount: natural_t = 0
        var info: processor_info_array_t?
        var infoCount: mach_msg_type_number_t = 0
        guard host_processor_info(mach_host_self(), PROCESSOR_CPU_LOAD_INFO,
                                  &cpuCount, &info, &infoCount) == KERN_SUCCESS,
              let info else { return nil }
        defer {
            vm_deallocate(mach_task_self_, vm_address_t(bitPattern: info),
                          vm_size_t(Int(infoCount) * MemoryLayout<integer_t>.stride))
        }

        var current: [[UInt32]] = []
        for core in 0..<Int(cpuCount) {
            let base = core * Int(CPU_STATE_MAX)
            current.append([
                UInt32(bitPattern: info[base + Int(CPU_STATE_USER)]),
                UInt32(bitPattern: info[base + Int(CPU_STATE_SYSTEM)]),
                UInt32(bitPattern: info[base + Int(CPU_STATE_IDLE)]),
                UInt32(bitPattern: info[base + Int(CPU_STATE_NICE)]),
            ])
        }
        defer { previous = current }
        guard previous.count == current.count else { return nil }  // need two ticks

        var perCore: [Double] = []
        var sumUser = 0.0, sumSys = 0.0, sumAll = 0.0
        for (now, before) in zip(current, previous) {
            // Wrapping subtraction: counters are 32-bit and roll over.
            let user = Double(now[0] &- before[0]) + Double(now[3] &- before[3])
            let sys = Double(now[1] &- before[1])
            let idle = Double(now[2] &- before[2])
            let all = user + sys + idle
            perCore.append(all > 0 ? (user + sys) / all : 0)
            sumUser += user; sumSys += sys; sumAll += all
        }
        guard sumAll > 0 else { return nil }

        var eLoad: Double?, pLoad: Double?
        if efficiencyCores > 0, efficiencyCores < perCore.count {
            let e = perCore.prefix(efficiencyCores), p = perCore.dropFirst(efficiencyCores)
            eLoad = e.reduce(0, +) / Double(e.count)
            pLoad = p.reduce(0, +) / Double(p.count)
        }
        var loads = [Double](repeating: 0, count: 3)
        getloadavg(&loads, 3)

        return CPUStats(total: (sumUser + sumSys) / sumAll,
                        user: sumUser / sumAll,
                        system: sumSys / sumAll,
                        perCore: perCore,
                        efficiencyCoreCount: efficiencyCores,
                        efficiency: eLoad, performance: pLoad,
                        loadAverage: loads,
                        uptime: bootTime.map { Date().timeIntervalSince($0) } ?? 0)
    }

    static func sysctlInt(_ name: String) -> Int? {
        var value: Int32 = 0
        var size = MemoryLayout<Int32>.size
        return sysctlbyname(name, &value, &size, nil, 0) == 0 ? Int(value) : nil
    }
}
