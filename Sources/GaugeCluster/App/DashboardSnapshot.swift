import SwiftUI
import AppKit

/// `GaugeCluster --render-dashboard <dir>` samples for a few seconds, writes
/// cluster.png and classic.png (2x) into <dir>, then quits. Handy for README
/// screenshots and for checking layout changes without clicking the menu bar.
@MainActor
enum DashboardSnapshot {
    /// True while rendering, so the cluster skips its ignition sweep.
    static private(set) var isRendering = false

    static func runIfRequested() {
        let args = CommandLine.arguments
        guard let i = args.firstIndex(of: "--render-dashboard"), i + 1 < args.count else { return }
        let dir = URL(fileURLWithPath: args[i + 1], isDirectory: true)
        isRendering = true
        let sampler = Sampler()
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(6))   // let deltas and history fill in
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            write(panel(ClusterView(), width: DashboardLayout.cluster.width), sampler, to: dir.appendingPathComponent("cluster.png"))
            write(panel(ClassicList(), width: DashboardLayout.classic.width), sampler, to: dir.appendingPathComponent("classic.png"))
            NSApp.terminate(nil)
        }
    }

    private static func panel<V: View>(_ content: V, width: CGFloat) -> some View {
        content
            .padding(.top, 14)
            .frame(width: width)
            .background(Theme.background)
            .foregroundStyle(Theme.ink)
            .environment(\.colorScheme, .dark)
    }

    private static func write<V: View>(_ view: V, _ sampler: Sampler, to url: URL) {
        let renderer = ImageRenderer(content: view.environment(sampler))
        renderer.scale = 2
        // Redraw into a plain 8-bit sRGB context: the renderer can hand back an
        // extended-range (HDR) image when glows are involved, which looks washed
        // out once saved as PNG.
        guard let cg = renderer.cgImage,
              let srgb = CGColorSpace(name: CGColorSpace.sRGB),
              let ctx = CGContext(data: nil, width: cg.width, height: cg.height, bitsPerComponent: 8,
                                  bytesPerRow: 0, space: srgb,
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else {
            print("render failed: \(url.lastPathComponent)")
            return
        }
        ctx.draw(cg, in: CGRect(x: 0, y: 0, width: cg.width, height: cg.height))
        guard let flat = ctx.makeImage(),
              let png = NSBitmapImageRep(cgImage: flat).representation(using: .png, properties: [:]) else {
            print("render failed: \(url.lastPathComponent)")
            return
        }
        try? png.write(to: url)
        print("wrote \(url.path)")
    }
}
