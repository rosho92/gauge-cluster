import SwiftUI
import AppKit

@main
struct GaugeClusterApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var sampler = Sampler()

    var body: some Scene {
        MenuBarExtra {
            PopoverView()
                .environment(sampler)
        } label: {
            MenuBarLabel(snapshot: sampler.latest)
        }
        .menuBarExtraStyle(.window)

        Settings {
            SettingsView()
                .environment(sampler)
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        // Menu bar only: no Dock icon, no main window.
        NSApp.setActivationPolicy(.accessory)
        if UpdateChecker.runIfRequested() { return }
        DashboardSnapshot.runIfRequested()
        UpdateChecker.shared.start()
    }
}
