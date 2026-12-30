import SwiftUI
import ServiceManagement

struct SettingsView: View {
    @Environment(Sampler.self) private var sampler
    @AppStorage("dashboard.layout") private var layout: DashboardLayout = .cluster
    @AppStorage("cluster.ignitionSweep") private var ignitionSweep = true
    @AppStorage("menubar.style") private var style: MenuBarStyle = .compact
    @AppStorage("menubar.v2.showNetwork") private var showNetwork = false
    @AppStorage("menubar.v2.showTemp") private var showTemp = false
    @AppStorage(UpdateChecker.enabledKey) private var autoCheck = true
    @State private var launchAtLogin = SMAppService.mainApp.status == .enabled

    private let updates = UpdateChecker.shared

    private var updateStatus: String {
        let current = "Version \(UpdateChecker.currentVersion ?? "unknown")"
        if let error = updates.installError { return "Couldn't update: \(error)" }
        return switch updates.status {
        case .idle: current
        case .checking: "Checking…"
        case .upToDate: "\(current) is the latest."
        case .failed: "\(current). Couldn't reach GitHub."
        case .available(let v): "\(current). Version \(v) is available."
        }
    }

    var body: some View {
        @Bindable var sampler = sampler
        Form {
            Section("Dashboard") {
                Picker("Layout", selection: $layout) {
                    Text("Instrument cluster").tag(DashboardLayout.cluster)
                    Text("Classic cards").tag(DashboardLayout.classic)
                }
                .pickerStyle(.segmented)
                if layout == .cluster {
                    Toggle("Sweep the needles when opened", isOn: $ignitionSweep)
                }
            }
            Section("Menu bar") {
                Picker("Style", selection: $style) {
                    Text("Compact").tag(MenuBarStyle.compact)
                    Text("Detailed").tag(MenuBarStyle.detailed)
                }
                .pickerStyle(.segmented)
                if style == .detailed {
                    Toggle("Show network throughput", isOn: $showNetwork)
                    Toggle("Show CPU temperature", isOn: $showTemp)
                }
            }
            Section("Sampling") {
                Picker("Update every", selection: $sampler.interval) {
                    Text("0.5 s").tag(0.5)
                    Text("1 s").tag(1.0)
                    Text("2 s").tag(2.0)
                    Text("5 s").tag(5.0)
                }
                Text("Slows to at least 2 s on battery to save power.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Section("Updates") {
                Toggle("Check for updates automatically", isOn: $autoCheck)
                HStack {
                    Text(updateStatus).font(.caption).foregroundStyle(.secondary)
                    Spacer()
                    if let version = updates.availableVersion {
                        UpdateButton(version: version)
                    } else {
                        Button("Check now") { Task { await updates.check() } }
                            .disabled(updates.status == .checking)
                    }
                }
            }
            Section("General") {
                Toggle("Launch at login", isOn: $launchAtLogin)
                    .onChange(of: launchAtLogin) { _, on in
                        try? on ? SMAppService.mainApp.register() : SMAppService.mainApp.unregister()
                    }
            }
        }
        .formStyle(.grouped)
        .frame(width: 400)
        .padding()
    }
}
