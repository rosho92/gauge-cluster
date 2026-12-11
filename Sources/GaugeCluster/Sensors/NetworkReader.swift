import Darwin
import Foundation

/// Throughput from interface byte counters (getifaddrs / AF_LINK if_data).
final class NetworkReader {
    private var previous: (inBytes: UInt64, outBytes: UInt64, at: Date)?

    func read() -> NetworkStats? {
        var ifap: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&ifap) == 0, let first = ifap else { return nil }
        defer { freeifaddrs(ifap) }

        var inBytes: UInt64 = 0, outBytes: UInt64 = 0
        var busiest: (name: String, bytes: UInt64)?
        var ipv4: [String: String] = [:]
        for ptr in sequence(first: first, next: { $0.pointee.ifa_next }) {
            let ifa = ptr.pointee
            if let addr = ifa.ifa_addr, addr.pointee.sa_family == UInt8(AF_INET) {
                var host = [CChar](repeating: 0, count: Int(NI_MAXHOST))
                if getnameinfo(addr, socklen_t(addr.pointee.sa_len), &host, socklen_t(host.count),
                               nil, 0, NI_NUMERICHOST) == 0 {
                    ipv4[String(cString: ifa.ifa_name)] = String(cString: host)
                }
                continue
            }
            guard let addr = ifa.ifa_addr, addr.pointee.sa_family == UInt8(AF_LINK),
                  let data = ifa.ifa_data?.assumingMemoryBound(to: if_data.self) else { continue }
            let flags = Int32(ifa.ifa_flags)
            guard flags & IFF_UP != 0, flags & IFF_LOOPBACK == 0 else { continue }
            let name = String(cString: ifa.ifa_name)
            // Skip virtual tunnels/bridges that would double-count traffic.
            guard name.hasPrefix("en") || name.hasPrefix("pdp_ip") else { continue }
            let i = UInt64(data.pointee.ifi_ibytes), o = UInt64(data.pointee.ifi_obytes)
            inBytes += i; outBytes += o
            if i + o > (busiest?.bytes ?? 0) { busiest = (name, i + o) }
        }

        let now = Date()
        defer { previous = (inBytes, outBytes, now) }
        guard let prev = previous else { return nil }
        let dt = now.timeIntervalSince(prev.at)
        guard dt > 0 else { return nil }
        // ifi_*bytes are 32-bit on some interfaces; clamp wraparound to zero.
        let dIn = inBytes >= prev.inBytes ? inBytes - prev.inBytes : 0
        let dOut = outBytes >= prev.outBytes ? outBytes - prev.outBytes : 0
        let primary = busiest?.name
        return NetworkStats(bytesInPerSec: Double(dIn) / dt,
                            bytesOutPerSec: Double(dOut) / dt,
                            primaryInterface: primary,
                            localIP: primary.flatMap { ipv4[$0] } ?? ipv4.first(where: { $0.key.hasPrefix("en") })?.value,
                            totalIn: inBytes, totalOut: outBytes)
    }
}
