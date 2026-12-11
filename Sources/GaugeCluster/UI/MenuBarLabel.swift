import SwiftUI
import AppKit

/// The always-visible menu bar item. SwiftUI menu bar labels only honour a
/// single Text/Image, so we draw a dense two-row "cluster" view and rasterize it
/// into a template image that adapts to light/dark menu bars.
struct MenuBarLabel: View {
    let snapshot: Snapshot
    @AppStorage("menubar.showNetwork") private var showNetwork = true
    @AppStorage("menubar.showTemp") private var showTemp = true

    var body: some View {
        if let image = render() {
            Image(nsImage: image)
        } else {
            Text("—")
        }
    }

    @MainActor private func render() -> NSImage? {
        let renderer = ImageRenderer(content: cluster)
        renderer.scale = NSScreen.main?.backingScaleFactor ?? 2
        guard let image = renderer.nsImage else { return nil }
        image.isTemplate = true
        return image
    }

    private var cluster: some View {
        HStack(spacing: 6) {
            stack("CPU", snapshot.cpu.map { Format.percent($0.total) })
            stack("MEM", snapshot.memory.map { Format.percent($0.usedFraction) })
            stack("GPU", snapshot.gpu.map { Format.percent($0.utilization) })
            if showTemp, let t = snapshot.thermal?.cpuTempC {
                stack("TMP", Format.temp(t))
            }
            if showNetwork, let n = snapshot.network {
                VStack(alignment: .trailing, spacing: -1) {
                    Text("↑\(Format.rate(n.bytesOutPerSec))")
                    Text("↓\(Format.rate(n.bytesInPerSec))")
                }
                .font(.system(size: 9, weight: .medium).monospacedDigit())
                .frame(minWidth: 40, alignment: .trailing)
            }
        }
        .foregroundStyle(.black)
        .frame(height: 22)
    }

    private func stack(_ title: String, _ value: String?) -> some View {
        VStack(spacing: -1) {
            Text(title).font(.system(size: 7, weight: .semibold))
            Text(value ?? "–").font(.system(size: 10, weight: .bold).monospacedDigit())
        }
        .frame(minWidth: 26)
    }
}
