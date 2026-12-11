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
                .foregroundStyle(LinearGradient(colors: [tint.opacity(0.28), tint.opacity(0.02)],
                                                startPoint: .top, endPoint: .bottom))
                .interpolationMethod(.monotone)
            LineMark(x: .value("t", point.offset), y: .value("v", point.element))
                .foregroundStyle(tint)
                .lineStyle(StrokeStyle(lineWidth: 1))
                .interpolationMethod(.monotone)
        }
        .chartXAxis(.hidden)
        .chartYAxis(.hidden)
        .chartYScale(domain: 0...(maxValue ?? max(values.max() ?? 1, 1)))
        .chartXScale(domain: 0...max(values.count - 1, 1))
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
            .background(Theme.well, in: RoundedRectangle(cornerRadius: 4))
    }
}
