import SwiftUI
import ServiceManagement

struct SettingsView: View {
    @Environment(Sampler.self) private var sampler
    @AppStorage("dashboard.layout") private var layout: DashboardLayout = .cluster
    @AppStorage("cluster.ignitionSweep") private var ignitionSweep = true
    @AppStorage("menubar.style") private var style: MenuBarStyle = .compact
    @AppStorage("menubar.v2.showNetwork") private var showNetwork = false
    @AppStorage("menubar.v2.showTemp") private var showTemp = false
    @State private var launchAtLogin = SMAppService.mainApp.status == .enabled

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
