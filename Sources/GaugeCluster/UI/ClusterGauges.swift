import SwiftUI

/// Big analog dial for the cluster layout: printed face, ticks and numerals,
/// a redline band, a value arc and a sprung needle, with a digital readout in
/// the lower bowl. The sweep is 240° so the readout sits clear of the
/// numerals at both ends of the scale.
struct ClusterDial<Readout: View>: View {
    /// Needle position, 0...1.
    let fraction: Double
    /// Numerals at each major tick, first to last.
    let labels: [String]
    var minorPerMajor = 5
    /// Where the redline band starts (0...1), or nil for none.
    var redline: Double? = Theme.redlineStart
    var size: CGFloat = 168
    /// Readout centre, below the pivot, as a fraction of the dial size.
    var readoutOffset: CGFloat = 0.24
    @ViewBuilder var readout: () -> Readout

    static var start: Double { 150 }
    static var sweep: Double { 240 }

    private var outer: CGFloat { size / 2 - 6 }        // tick ring
    private static var numeralSize: CGFloat { 10.5 }
    /// Inner edge of the redline band; numerals start inside it.
    private var numeralRing: CGFloat { outer - 14 }
    /// Value arc: inside the deepest numeral, with a little air.
    private var arcRadius: CGFloat {
        let deepest = labels.indices.map { 2 * numeralExtent($0) }.max() ?? 0
        return numeralRing - deepest - 5
    }

    /// Fraction of the scale at label index `i`.
    private func labelFraction(_ i: Int) -> Double { Double(i) / Double(max(labels.count - 1, 1)) }

    /// How far a numeral reaches along the radius: wide labels at the sides
    /// of the dial reach further than the same label at the top.
    private func numeralExtent(_ i: Int) -> CGFloat {
        guard !labels[i].isEmpty else { return 0 }
        let a = Angle.degrees(Self.start + Self.sweep * labelFraction(i)).radians
        let halfW = CGFloat(labels[i].count) * Self.numeralSize * 0.31
        let halfH = Self.numeralSize * 0.5
        return abs(cos(a)) * halfW + abs(sin(a)) * halfH
    }
    private var needleLength: CGFloat { arcRadius + 4 }

    var body: some View {
        let f = min(max(fraction, 0), 1)
        let hot = redline.map { f >= $0 } ?? false
        ZStack {
            face
            // Value arc: animatable trim on a circle, rotated to the scale start.
            Circle()
                .trim(from: 0, to: f * Self.sweep / 360)
                .stroke(hot ? AnyShapeStyle(Theme.redline) : AnyShapeStyle(Theme.accentGradient),
                        style: StrokeStyle(lineWidth: 3, lineCap: .round))
                .rotationEffect(.degrees(Self.start))
                .frame(width: arcRadius * 2, height: arcRadius * 2)
            readout()
                .offset(y: size * readoutOffset)
            // The needle stops short of the numerals so it never covers them;
            // a lit marker on the tick ring carries the reading out to the scale.
            Capsule()
                .fill(Theme.redline)
                .frame(width: 2.5, height: 10)
                .shadow(color: Theme.redline.opacity(0.8), radius: 3)
                .offset(y: -(outer - 4.5))
                .rotationEffect(.degrees(Self.start + Self.sweep * f + 90))
            Needle()
                .fill(Theme.redline)
                .frame(width: 5, height: needleLength + 12)
                .offset(y: -(needleLength - 12) / 2)
                .shadow(color: Theme.redline.opacity(0.6), radius: 3)
                .rotationEffect(.degrees(Self.start + Self.sweep * f + 90))
            Circle()
                .fill(Color(red: 0.04, green: 0.10, blue: 0.13))
                .overlay(Circle().stroke(Color.white.opacity(0.25), lineWidth: 1))
                .frame(width: 10, height: 10)
        }
        .frame(width: size, height: size)
        .animation(.interpolatingSpring(stiffness: 90, damping: 14), value: f)
    }

    /// Everything that doesn't move, drawn once per update.
    private var face: some View {
        Canvas { ctx, canvas in
            let c = CGPoint(x: canvas.width / 2, y: canvas.height / 2)
            func pt(_ frac: Double, _ r: CGFloat) -> CGPoint {
                let a = Angle.degrees(Self.start + Self.sweep * frac).radians
                return CGPoint(x: c.x + r * cos(a), y: c.y + r * sin(a))
            }
            func arc(_ from: Double, _ to: Double, _ r: CGFloat) -> Path {
                Path { p in
                    p.addArc(center: c, radius: r,
                             startAngle: .degrees(Self.start + Self.sweep * from),
                             endAngle: .degrees(Self.start + Self.sweep * to), clockwise: false)
                }
            }

            // Face: soft dome with a hairline bezel.
            let faceRect = CGRect(x: 1, y: 1, width: canvas.width - 2, height: canvas.height - 2)
            ctx.fill(Path(ellipseIn: faceRect), with: .radialGradient(
                Gradient(colors: [Color.white.opacity(0.07), Color.black.opacity(0.28)]),
                center: CGPoint(x: c.x, y: c.y * 0.85), startRadius: 0, endRadius: canvas.width * 0.62))
            ctx.stroke(Path(ellipseIn: faceRect), with: .color(.white.opacity(0.12)), lineWidth: 1)
            ctx.stroke(Path(ellipseIn: faceRect.insetBy(dx: 2.5, dy: 2.5)), with: .color(.black.opacity(0.35)), lineWidth: 2)

            // Ticks.
            let majors = max(labels.count - 1, 1)
            let total = majors * minorPerMajor
            for i in 0...total {
                let t = Double(i) / Double(total)
                let major = i % minorPerMajor == 0
                var tick = Path()
                tick.move(to: pt(t, outer))
                tick.addLine(to: pt(t, outer - (major ? 9 : 4.5)))
                let inRed = redline.map { t >= $0 } ?? false
                ctx.stroke(tick, with: .color(inRed ? Theme.redline : major ? Theme.inkDim : Theme.inkFaint),
                           style: StrokeStyle(lineWidth: major ? 1.6 : 0.8, lineCap: .round))
            }

            // Redline band, between the ticks and the numerals.
            if let r = redline {
                ctx.stroke(arc(r, 1, outer - 11.5), with: .color(Theme.redline.opacity(0.55)), lineWidth: 2)
            }

            // Numerals. Each is pulled in just far enough to clear the tick
            // ends: wide labels at the sides of the dial sit further in.
            for (i, label) in labels.enumerated() where !label.isEmpty {
                let t = labelFraction(i)
                let inRed = redline.map { t >= $0 } ?? false
                ctx.draw(Text(label)
                            .font(.system(size: Self.numeralSize, weight: .semibold, design: .rounded))
                            .foregroundStyle(inRed ? Theme.redline : Theme.inkDim),
                         at: pt(t, numeralRing - 1 - numeralExtent(i)))
            }

            // Track behind the value arc.
            ctx.stroke(arc(0, 1, arcRadius), with: .color(Theme.hairline), lineWidth: 3)
            if let r = redline {
                ctx.stroke(arc(r, 1, arcRadius), with: .color(Theme.redline.opacity(0.18)), lineWidth: 3)
            }
        }
    }
}

/// Tapered needle pointing up, with a short counterweight tail at the bottom.
/// The pivot is 12 pt above the bottom edge.
private struct Needle: Shape {
    func path(in r: CGRect) -> Path {
        let pivotY = r.maxY - 12
        return Path { p in
            p.move(to: CGPoint(x: r.midX, y: r.minY))
            p.addLine(to: CGPoint(x: r.midX + r.width / 2, y: pivotY))
            p.addLine(to: CGPoint(x: r.midX + r.width * 0.3, y: r.maxY))
            p.addLine(to: CGPoint(x: r.midX - r.width * 0.3, y: r.maxY))
            p.addLine(to: CGPoint(x: r.midX - r.width / 2, y: pivotY))
            p.closeSubpath()
        }
    }
}

/// Mechanical odometer: dark drums with the last digit inverted, like the
/// tenths wheel on a car.
struct Odometer: View {
    /// Value in tenths of the unit, e.g. 482137 → 48213.7.
    let tenths: Int
    let unit: String
    var digits = 6

    var body: some View {
        let s = String(String(max(tenths, 0) % Int(pow(10, Double(digits)))).suffix(digits))
        let padded = String(repeating: "0", count: max(0, digits - s.count)) + s
        HStack(spacing: 4) {
            HStack(spacing: 1) {
                ForEach(Array(padded.enumerated()), id: \.offset) { i, ch in
                    let last = i == digits - 1
                    Text(String(ch))
                        .font(.system(size: 10.5, weight: .semibold, design: .rounded).monospacedDigit())
                        .foregroundStyle(last ? Color.black.opacity(0.85) : Color.white.opacity(0.9))
                        .frame(width: 9, height: 14)
                        .background(
                            LinearGradient(colors: last
                                           ? [Color(white: 0.86), .white, Color(white: 0.86)]
                                           : [Color(white: 0.06), Color(white: 0.16), Color(white: 0.06)],
                                           startPoint: .top, endPoint: .bottom),
                            in: RoundedRectangle(cornerRadius: 1.5))
                        .contentTransition(.numericText())
                }
            }
            .padding(2)
            .background(Color.black, in: RoundedRectangle(cornerRadius: 3))
            .overlay(RoundedRectangle(cornerRadius: 3).stroke(Color.white.opacity(0.1), lineWidth: 1))
            Text(unit).font(.system(size: 8, weight: .bold)).foregroundStyle(Theme.inkFaint)
        }
        .animation(.easeOut(duration: 0.3), value: tenths)
    }
}

/// Segmented bar gauge for the centre screen (temperature, fuel). Segments
/// in the warning zone light coral.
struct SegmentGauge: View {
    let title: String
    let value: String
    let fraction: Double?
    let low: String
    let high: String
    /// Warning zone: the top of the scale (temperature) or the bottom (fuel).
    var warnHigh = true
    var segments = 12

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack {
                Text(title).font(.system(size: 8.5, weight: .bold)).tracking(1.2).foregroundStyle(Theme.inkDim)
                Spacer()
                Text(value).font(Theme.mono(10.5).weight(.semibold)).foregroundStyle(Theme.ink)
            }
            HStack(spacing: 4) {
                Text(low).font(.system(size: 7.5, weight: .bold)).foregroundStyle(Theme.inkFaint)
                HStack(spacing: 1.5) {
                    ForEach(0..<segments, id: \.self) { i in
                        let mid = (Double(i) + 0.5) / Double(segments)
                        let lit = fraction.map { mid <= $0 } ?? false
                        let warn = warnHigh ? mid >= 0.8 : mid <= 0.17
                        let color = warn ? Theme.redline : Theme.accent
                        RoundedRectangle(cornerRadius: 1)
                            .fill(lit ? color : Theme.hairline)
                            .shadow(color: lit ? color.opacity(0.5) : .clear, radius: 2)
                            .frame(height: 5)
                    }
                }
                Text(high).font(.system(size: 7.5, weight: .bold)).foregroundStyle(Theme.inkFaint)
            }
        }
        .animation(.easeOut(duration: 0.25), value: fraction)
    }
}

/// Thin labelled meter for the centre screen (GPU, RAM).
struct MeterRow: View {
    let title: String
    let value: String
    let fraction: Double?
    var tint: AnyShapeStyle = AnyShapeStyle(Theme.accentGradient)

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack {
                Text(title).font(.system(size: 8.5, weight: .bold)).tracking(1.2).foregroundStyle(Theme.inkDim)
                Spacer()
                Text(value).font(Theme.mono(10.5).weight(.semibold)).foregroundStyle(Theme.ink)
            }
            GeometryReader { g in
                ZStack(alignment: .leading) {
                    Capsule().fill(Theme.hairline)
                    Capsule().fill(tint).frame(width: g.size.width * min(max(fraction ?? 0, 0), 1))
                }
            }
            .frame(height: 5)
        }
        .animation(.easeOut(duration: 0.25), value: fraction)
    }
}

/// One dashboard warning lamp: dark until its condition is met, then lit
/// with a soft glow. Hover for what it means.
struct TellTale: View {
    let symbol: String
    let help: String
    /// nil = off.
    let color: Color?

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(color ?? Color.white.opacity(0.16))
            .shadow(color: (color ?? .clear).opacity(0.8), radius: 4)
            .frame(width: 20, height: 18)
            .help(color == nil ? help : "\(help): on")
            .animation(.easeOut(duration: 0.3), value: color == nil)
    }
}
