import Foundation
import Observation

/// Asks GitHub at launch and once a day whether a newer release exists.
/// Nothing is downloaded or installed until you click Update.
@MainActor
@Observable
final class UpdateChecker {
    enum Status: Equatable {
        case idle, checking, upToDate, failed
        case available(String)
    }

    static let shared = UpdateChecker()
    nonisolated static let repo = "rosho92/gauge-cluster"
    static let releasePage = URL(string: "https://github.com/\(repo)/releases/latest")!
    /// UserDefaults key for the Settings toggle. On unless switched off.
    static let enabledKey = "updates.autoCheck"
    private static let lastCheckKey = "updates.lastCheck"
    private static let day: TimeInterval = 24 * 60 * 60

    private(set) var status: Status = .idle
    private(set) var isInstalling = false
    private(set) var installError: String?
    private var loop: Task<Void, Never>?

    /// nil when run outside the app bundle, such as with `swift run`.
    static var currentVersion: String? {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
    }

    var availableVersion: String? {
        if case .available(let v) = status { return v }
        return nil
    }

    /// Checks at launch, then daily. Waking hourly means a Mac that was asleep
    /// catches up soon after it wakes.
    func start() {
        guard loop == nil, Self.currentVersion != nil else { return }
        loop = Task { [weak self] in
            var first = true
            while !Task.isCancelled {
                await self?.checkIfDue(atLaunch: first)
                first = false
                try? await Task.sleep(for: .seconds(60 * 60))
            }
        }
    }

    private func checkIfDue(atLaunch: Bool) async {
        let defaults = UserDefaults.standard
        guard defaults.object(forKey: Self.enabledKey) as? Bool ?? true else { return }
        let last = defaults.object(forKey: Self.lastCheckKey) as? Date ?? .distantPast
        guard atLaunch || abs(last.timeIntervalSinceNow) >= Self.day else { return }
        await check()
    }

    func check() async {
        guard status != .checking, let current = Self.currentVersion else { return }
        let previous = status
        status = .checking
        do {
            let latest = try await Self.latestVersion()
            UserDefaults.standard.set(Date(), forKey: Self.lastCheckKey)
            status = Self.isNewer(latest, than: current) ? .available(latest) : .upToDate
        } catch {
            // Offline or rate limited: keep a known update on show, try again later.
            if case .available = previous { status = previous } else { status = .failed }
        }
    }

    /// The newest published release's version, without the leading "v".
    nonisolated static func latestVersion() async throws -> String {
        struct Release: Decodable { let tag_name: String }
        var request = URLRequest(url: URL(string: "https://api.github.com/repos/\(repo)/releases/latest")!,
                                 cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 15)
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        let (data, response) = try await URLSession.shared.data(for: request)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
        let tag = try JSONDecoder().decode(Release.self, from: data).tag_name
        // Releases are tagged v1.2 or v1.2.3; the version goes into a URL.
        guard tag.wholeMatch(of: #/v[0-9]+(\.[0-9]+)*/#) != nil else { throw URLError(.cannotParseResponse) }
        return String(tag.dropFirst())
    }

    /// Compares number by number, so 0.10 is newer than 0.9 and 1.0 equals 1.0.0.
    nonisolated static func isNewer(_ a: String, than b: String) -> Bool {
        let x = a.split(separator: ".").map { Int($0) ?? 0 }
        let y = b.split(separator: ".").map { Int($0) ?? 0 }
        for i in 0..<max(x.count, y.count) {
            let l = i < x.count ? x[i] : 0, r = i < y.count ? y[i] : 0
            if l != r { return l > r }
        }
        return false
    }

    /// Installs the available update and relaunches. On failure the message
    /// stays in `installError` and the UI offers the download page instead.
    func install() async {
        guard let version = availableVersion, !isInstalling else { return }
        isInstalling = true
        installError = nil
        do {
            try await UpdateInstaller.install(version: version, from: Self.downloadURL(version))
            try UpdateInstaller.relaunch()
        } catch {
            installError = error.localizedDescription
            isInstalling = false
        }
    }

    nonisolated private static func downloadURL(_ version: String) -> URL {
        URL(string: "https://github.com/\(repo)/releases/download/v\(version)/GaugeCluster.zip")!
    }

    /// Command line helpers, used by scripts/test-update.sh:
    /// `--check-update [version]` prints the result, optionally pretending to
    /// be another version. `--install-update` installs the latest release.
    static func runIfRequested() -> Bool {
        let args = CommandLine.arguments
        if let i = args.firstIndex(of: "--check-update") {
            let current = i + 1 < args.count ? args[i + 1] : (currentVersion ?? "0")
            Task {
                do {
                    let latest = try await latestVersion()
                    print(isNewer(latest, than: current) ? "update available: \(current) -> \(latest)"
                                                         : "up to date: \(current) (latest \(latest))")
                    exit(0)
                } catch {
                    print("check failed: \(error.localizedDescription)")
                    exit(1)
                }
            }
            return true
        }
        if args.contains("--install-update") {
            Task {
                await shared.check()
                await shared.install()
                // A successful install quits through relaunch().
                if !shared.isInstalling {
                    print("not updated: \(shared.installError ?? "no newer version found")")
                    exit(1)
                }
            }
            return true
        }
        return false
    }
}
