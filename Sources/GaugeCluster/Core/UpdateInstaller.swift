import AppKit
import Security

/// Downloads a release zip, checks it, swaps it in for the running app and
/// relaunches. Only runs when the user clicks Update.
///
/// The app isn't signed with an Apple developer certificate, so trust rests on
/// the zip coming over HTTPS from this project's GitHub releases. The checks
/// below catch damaged or mismatched downloads, not a compromised repository.
enum UpdateInstaller {
    enum Failure: LocalizedError {
        case notInstalled, notWritable, download, unpack, invalid

        var errorDescription: String? {
            switch self {
            case .notInstalled: "Move GaugeCluster to your Applications folder first, then update."
            case .notWritable: "GaugeCluster can't change the folder it's in."
            case .download: "The download didn't finish."
            case .unpack: "The download couldn't be unpacked."
            case .invalid: "The download didn't pass its checks, so nothing was changed."
            }
        }
    }

    /// Replaces the app on disk. The caller then calls `relaunch()`.
    static func install(version: String, from zip: URL) async throws {
        let app = Bundle.main.bundleURL
        let fm = FileManager.default
        // Opened straight from Downloads, macOS runs a read-only hidden copy.
        guard app.pathExtension == "app", !app.path.contains("/AppTranslocation/") else { throw Failure.notInstalled }
        guard fm.isWritableFile(atPath: app.deletingLastPathComponent().path) else { throw Failure.notWritable }

        // Same volume as the app, so the swap is a rename.
        let work = try fm.url(for: .itemReplacementDirectory, in: .userDomainMask, appropriateFor: app, create: true)
        defer { try? fm.removeItem(at: work) }

        let (temp, response) = try await URLSession.shared.download(from: zip)
        defer { try? fm.removeItem(at: temp) }
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw Failure.download }

        guard try run("/usr/bin/ditto", "-x", "-k", temp.path, work.path) == 0 else { throw Failure.unpack }
        let fresh = work.appendingPathComponent("GaugeCluster.app")
        guard let bundle = Bundle(url: fresh),
              bundle.bundleIdentifier == Bundle.main.bundleIdentifier,
              bundle.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String == version,
              hasValidSignature(fresh) else { throw Failure.invalid }

        _ = try fm.replaceItemAt(app, withItemAt: fresh)
    }

    /// Opens the new copy once this process has quit.
    @MainActor
    static func relaunch() throws {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/bin/sh")
        p.arguments = ["-c", "while kill -0 \"$1\" 2>/dev/null; do sleep 0.2; done; exec /usr/bin/open \"$2\"",
                       "relaunch", String(ProcessInfo.processInfo.processIdentifier), Bundle.main.bundleURL.path]
        try p.run()
        NSApp.terminate(nil)
    }

    private static func hasValidSignature(_ url: URL) -> Bool {
        var code: SecStaticCode?
        guard SecStaticCodeCreateWithPath(url as CFURL, [], &code) == errSecSuccess, let code else { return false }
        let flags = SecCSFlags(rawValue: kSecCSCheckAllArchitectures | kSecCSStrictValidate)
        return SecStaticCodeCheckValidity(code, flags, nil) == errSecSuccess
    }

    private static func run(_ tool: String, _ args: String...) throws -> Int32 {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: tool)
        p.arguments = args
        try p.run()
        p.waitUntilExit()
        return p.terminationStatus
    }
}
