import SwiftUI
import Charts

/// Small area chart for metric history: thin line over a faint fill.
struct Sparkline: View {
    let values: [Double]
    var maxValue: Double? = 1
    var tint: Color = Theme.accent

    var body: some View {
        Chart(Array(values.enumerated()), id: \.offset) { point in
            AreaMark(x: .value("t", point.offset), y: .value("v", point.element))
                .foregroundStyle(LinearGradient(colors: [tint.opacity(0.30), tint.opacity(0.02)],
                                                startPoint: .top, endPoint: .bottom))
                .interpolationMethod(.monotone)
            LineMark(x: .value("t", point.offset), y: .value("v", point.element))
                .foregroundStyle(tint)
                .lineStyle(StrokeStyle(lineWidth: 1.2))
                .interpolationMethod(.monotone)
        }
        .chartXAxis(.hidden)
        .chartYAxis(.hidden)
        .chartYScale(domain: 0...(maxValue ?? max(values.max() ?? 1, 1)))
        .chartXScale(domain: 0...max(values.count - 1, 1))
    }
}

/// Percent-over-time chart: mint→sky line on a soft fill, faint 50% / 100%
/// gridlines, time ticks along the bottom. Used for CPU, GPU and RAM.
struct TimeChart: View {
    let points: [HistoryPoint]
    let range: HistoryRange

    var body: some View {
        let now = Date()
        Chart {
            ForEach(points) { p in
                AreaMark(x: .value("Time", p.time), y: .value("Load", p.value))
                    .foregroundStyle(LinearGradient(colors: [Theme.accent.opacity(0.32), Theme.cool.opacity(0.02)],
                                                    startPoint: .top, endPoint: .bottom))
                    .interpolationMethod(.monotone)
                LineMark(x: .value("Time", p.time), y: .value("Load", p.value))
                    .foregroundStyle(Theme.accentGradient)
                    .lineStyle(StrokeStyle(lineWidth: 1.4, lineCap: .round))
                    .interpolationMethod(.monotone)
            }
            RuleMark(y: .value("Redline", Theme.redlineStart))
                .foregroundStyle(Theme.redline.opacity(0.35))
                .lineStyle(StrokeStyle(lineWidth: 0.8, dash: [3, 3]))
        }
        .chartXScale(domain: now.addingTimeInterval(-range.seconds)...now)
        .chartYScale(domain: 0...1)
        .chartYAxis {
            AxisMarks(position: .trailing, values: [0.5, 1.0]) { v in
                AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5)).foregroundStyle(Theme.hairline)
                AxisValueLabel {
                    if let d = v.as(Double.self) { Text(Format.percent(d)).font(.system(size: 8)).foregroundStyle(Theme.inkFaint) }
                }
            }
        }
        .chartXAxis {
            AxisMarks(values: .stride(by: .minute, count: range == .fiveMinutes ? 1 : 15)) { _ in
                AxisValueLabel(format: .dateTime.hour(.defaultDigits(amPM: .omitted)).minute())
                    .font(.system(size: 8))
                    .foregroundStyle(Theme.inkFaint)
            }
        }
        .overlay {
            if points.count < 2 {
                Text(range == .oneHour ? "Collecting…" : "Sampling…").gaugeLabel(10, color: Theme.inkFaint)
            }
        }
    }
}

/// Sparkline in an inset well, for the full-width history charts.
struct HistoryChart: View {
    let values: [Double]
    var maxValue: Double? = 1
    var tint: Color = Theme.accent

    var body: some View {
        Sparkline(values: values, maxValue: maxValue, tint: tint)
            .padding(4)
            .background(Theme.well, in: RoundedRectangle(cornerRadius: 6))
    }
}
