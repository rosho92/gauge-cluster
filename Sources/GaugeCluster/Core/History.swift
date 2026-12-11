import Foundation

/// How far back the history charts look.
enum HistoryRange: String, CaseIterable, Identifiable, Sendable {
    case fiveMinutes = "5m"
    case oneHour = "1h"
    var id: String { rawValue }
    var seconds: TimeInterval { self == .fiveMinutes ? 300 : 3600 }
}

struct HistoryPoint: Sendable, Identifiable {
    var id: Date { time }
    var time: Date
    var value: Double
}

/// Two-resolution history for one metric: every sample for the last few
/// minutes, plus 10-second averages for the last hour. Fixed memory either way.
struct MetricHistory {
    private var fine = RingBuffer<HistoryPoint>(capacity: 600)
    private var coarse = RingBuffer<HistoryPoint>(capacity: 360)
    private var bucketStart: Date?
    private var bucketSum = 0.0
    private var bucketCount = 0
    private static let bucket: TimeInterval = 10

    mutating func append(_ value: Double, at time: Date = Date()) {
        fine.append(HistoryPoint(time: time, value: value))
        if bucketStart == nil { bucketStart = time }
        bucketSum += value
        bucketCount += 1
        if let start = bucketStart, time.timeIntervalSince(start) >= Self.bucket {
            coarse.append(HistoryPoint(time: start.addingTimeInterval(Self.bucket / 2),
                                       value: bucketSum / Double(bucketCount)))
            bucketStart = time
            bucketSum = 0
            bucketCount = 0
        }
    }

    func points(_ range: HistoryRange, now: Date = Date()) -> [HistoryPoint] {
        let cutoff = now.addingTimeInterval(-range.seconds)
        let source = range == .fiveMinutes ? fine : coarse
        return source.filter { $0.time >= cutoff }
    }

    /// Plain values, newest last (for the small sparklines).
    var recent: [Double] { fine.suffix(120).map(\.value) }

    var peak: Double { fine.map(\.value).max() ?? 0 }
}
