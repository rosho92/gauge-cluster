import SwiftUI
import AppKit

/// Which dashboard the popover shows. Picked in Settings.
enum DashboardLayout: String, CaseIterable, Identifiable {
    /// Instrument panel: twin dials in a binnacle, warning lamps, and a
    /// tabbed trip computer holding every module's full detail.
    case cluster
    /// Card list: every module stacked, each expanding in place.
    case classic
    var id: String { rawValue }

    var width: CGFloat { self == .cluster ? 520 : 360 }
}

/// The combined dashboard popover: header, the chosen layout, footer.
/// Either layout keeps every module's full detail (history, breakdowns,
/// top processes), so nothing needs a separate popover.
struct PopoverView: View {
    @Environment(Sampler.self) private var sampler
    /// Measured height of the module stack. MenuBarExtra windows size to the
    /// content's ideal size, and a bare ScrollView's ideal height is ~0, so we
    /// size the scroll area explicitly: content height, capped to the screen.
    @State private var contentHeight: CGFloat = 600
    @AppStorage("history.range") private var range: HistoryRange = .fiveMinutes
    @AppStorage("dashboard.layout") private var layout: DashboardLayout = .cluster

    var body: some View {
        VStack(spacing: 0) {
            header
            ScrollView {
                Group {
                    switch layout {
                    case .cluster:
                        ClusterView()
                    case .classic:
                        ClassicList()
                    }
                }
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { contentHeight = $0 }
            }
            .scrollIndicators(.never)
            .frame(height: min(contentHeight, maxScrollHeight))
            footer
        }
        .frame(width: layout.width)
        .background(Theme.background)
        .foregroundStyle(Theme.ink)
        .preferredColorScheme(.dark)
    }

    /// Screen height minus room for the menu bar, header and footer.
    private var maxScrollHeight: CGFloat {
        (NSScreen.main?.visibleFrame.height ?? 900) - 140
    }

    private var header: some View {
        HStack(spacing: 8) {
            Image(systemName: "gauge.with.dots.needle.67percent")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Theme.accentGradient)
            Text("Gauge Cluster").font(Theme.heading(16)).foregroundStyle(Theme.ink)
            Spacer()
            // History range for the CPU / GPU / RAM graphs.
            HStack(spacing: 4) {
                ForEach(HistoryRange.allCases) { r in
                    Button(r.rawValue) { range = r }
                        .buttonStyle(OutlineButtonStyle(active: range == r))
                }
            }
            let state = sampler.latest.thermal?.state
            // Warning-lamp style: dim when nominal, lit when the system is throttling.
            HStack(spacing: 5) {
                Circle().fill(thermalColor(state)).frame(width: 6, height: 6)
                    .shadow(color: thermalColor(state).opacity(state == .serious || state == .critical ? 0.8 : 0), radius: 4)
                    .help("Thermal state: \(thermalLabel(state))")
            }
        }
        .padding(.horizontal, 16).padding(.top, 14).padding(.bottom, 10)
    }

    private func thermalColor(_ state: ProcessInfo.ThermalState?) -> Color {
        switch state {
        case .critical: Theme.redline
        case .serious: Theme.caution
        case .fair: Theme.caution.opacity(0.6)
        default: Theme.accent
        }
    }

    // MARK: Footer

    private var footer: some View {
        HStack {
            if let version = UpdateChecker.shared.availableVersion {
                UpdateButton(version: version).buttonStyle(OutlineButtonStyle())
            } else {
                Text("Gauge Cluster").gaugeLabel(12, color: Theme.inkFaint)
            }
            Spacer()
            Button { NSApp.terminate(nil) } label: { Text("Quit").gaugeLabel(12) }
                .buttonStyle(.plain)
            SettingsLink {
                Image(systemName: "gearshape.fill").font(.system(size: 14)).foregroundStyle(Theme.accent)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 16).padding(.vertical, 10)
    }

    private func thermalLabel(_ state: ProcessInfo.ThermalState?) -> String {
        switch state {
        case .nominal: "Nominal"
        case .fair: "Fair"
        case .serious: "Serious"
        case .critical: "Critical"
        default: "—"
        }
    }
}

/// Installs the update in place. If that fails, becomes a link to the download.
struct UpdateButton: View {
    let version: String
    private let updates = UpdateChecker.shared

    var body: some View {
        if let error = updates.installError {
            Button("Download \(version)") { NSWorkspace.shared.open(UpdateChecker.releasePage) }
                .help("Couldn't update: \(error)")
        } else {
            Button(updates.isInstalling ? "Updating…" : "Update to \(version)") {
                Task { await updates.install() }
            }
            .disabled(updates.isInstalling)
            .help("Downloads the new version from GitHub, then reopens Gauge Cluster.")
        }
    }
}

/// Classic layout: every module stacked as a card that expands in place.
struct ClassicList: View {
    @Environment(Sampler.self) private var sampler

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            // Battery is skipped on Macs without one.
            ForEach(Module.allCases.filter { $0 != .battery || sampler.latest.battery != nil }) { m in
                ModuleSection(m.title, id: m.rawValue) {
                    ModuleContent(module: m, part: .summary)
                } detail: {
                    ModuleContent(module: m, part: .detail)
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.bottom, 4)
    }
}
