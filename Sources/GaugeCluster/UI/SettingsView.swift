import SwiftUI
import ServiceManagement

struct SettingsView: View {
    @Environment(Sampler.self) private var sampler
    @AppStorage("menubar.showNetwork") private var showNetwork = true
    @AppStorage("menubar.showTemp") private var showTemp = true
    @State private var launchAtLogin = SMAppService.mainApp.status == .enabled

    var body: some View {
        @Bindable var sampler = sampler
        Form {
            Section("Menu bar") {
                Toggle("Show network throughput", isOn: $showNetwork)
                Toggle("Show CPU temperature", isOn: $showTemp)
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
