import SwiftUI
import Charts

/// Small area chart for metric history.
struct Sparkline: View {
    let values: [Double]
    var maxValue: Double? = 1
    var tint: Color = .accentColor

    var body: some View {
        Chart(Array(values.enumerated()), id: \.offset) { point in
            AreaMark(x: .value("t", point.offset), y: .value("v", point.element))
                .foregroundStyle(tint.opacity(0.25).gradient)
            LineMark(x: .value("t", point.offset), y: .value("v", point.element))
                .foregroundStyle(tint)
                .lineStyle(StrokeStyle(lineWidth: 1.2))
        }
        .chartXAxis(.hidden)
        .chartYAxis(.hidden)
        .chartYScale(domain: 0...(maxValue ?? max(values.max() ?? 1, 1)))
        .chartXScale(domain: 0...max(values.count - 1, 1))
    }
}
