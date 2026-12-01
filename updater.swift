// Automatic updates from GitHub Releases.
import AppKit
import CryptoKit

final class Updater {
    private static let latestURL = URL(
        string: "https://api.github.com/repos/affireyy/ascii-world/releases/latest")!
    private static let listURL = "https://api.github.com/repos/affireyy/ascii-world/releases?per_page=100&page="
    private static let releasesPage = URL(
        string: "https://github.com/affireyy/ascii-world/releases")!
    private static let assetName = "AsciiWorld.dmg"
    private static let checkInterval: TimeInterval = 6 * 60 * 60

    private struct Release: Decodable {
        struct Asset: Decodable {
            let name: String
            let browser_download_url: URL
            let digest: String?      // "sha256:<hex>", filled in by GitHub
        }
        let tag_name: String
        let assets: [Asset]
        let draft: Bool
        let prerelease: Bool

        var version: String {
            tag_name.hasPrefix("v") ? String(tag_name.dropFirst()) : tag_name
        }
    }

    private struct Version: Comparable {
        let numbers: [Int]
        let beta: Int?

        init?(_ string: String) {
            let parts = string.split(separator: "-", omittingEmptySubsequences: false)
            guard parts.count <= 2 else { return nil }
            let components = parts[0].split(separator: ".", omittingEmptySubsequences: false)
            guard !components.isEmpty, components.allSatisfy({
                !$0.isEmpty && $0.allSatisfy { $0.isASCII && $0.isNumber }
            }) else { return nil }
            let values = components.compactMap { Int($0) }
            guard values.count == components.count else { return nil }
            var betaNumber: Int?
            if parts.count == 2 {
                let suffix = parts[1].split(separator: ".", omittingEmptySubsequences: false)
                guard suffix.count == 2, suffix[0] == "beta", !suffix[1].isEmpty,
                      suffix[1].allSatisfy({ $0.isASCII && $0.isNumber }),
                      let number = Int(suffix[1]), number > 0 else { return nil }
                betaNumber = number
            }
            numbers = values
            beta = betaNumber
        }

        static func < (left: Version, right: Version) -> Bool {
            for i in 0..<max(left.numbers.count, right.numbers.count) {
                let a = i < left.numbers.count ? left.numbers[i] : 0
                let b = i < right.numbers.count ? right.numbers[i] : 0
                if a != b { return a < b }
            }
            switch (left.beta, right.beta) {
            case let (a?, b?): return a < b
            case (.some, nil): return true
            default: return false
            }
        }

        static func == (left: Version, right: Version) -> Bool {
            !(left < right) && !(right < left)
        }
    }

    private struct Failure: LocalizedError {
        let errorDescription: String?
        init(_ message: String) { errorDescription = message }
    }

    static var currentVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "AsciiWorldReleaseVersion") as? String ??
            Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0"
    }

    // Called just before the app quits to restart into a new version.
    var willRelaunch: () -> Void = {}

    // These are only touched on the main thread.
    private var busy = false
    var isBusy: Bool { busy }
    private var failedVersions: Set<String> = []
    private var timer: Timer?

    var isAutomatic: Bool {
        get { UserDefaults.standard.object(forKey: "autoUpdate") as? Bool ?? true }
        set { UserDefaults.standard.set(newValue, forKey: "autoUpdate") }
    }

    var includePrereleases: Bool {
        get { UserDefaults.standard.bool(forKey: "includePrereleases") }
        set { UserDefaults.standard.set(newValue, forKey: "includePrereleases") }
    }

    func start() {
        // Wait a little so a check at login doesn't run before the network is up.
        DispatchQueue.main.asyncAfter(deadline: .now() + 15) { [weak self] in
            self?.check(userInitiated: false)
        }
        let t = Timer(timeInterval: Updater.checkInterval, repeats: true) { [weak self] _ in
            self?.check(userInitiated: false)
        }
        t.tolerance = 10 * 60
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    // Automatic checks stay silent. Checks from the menu report every outcome.
    func check(userInitiated: Bool) {
        if !userInitiated && !isAutomatic { return }
        if busy {
            if userInitiated { _ = ask("An update check is already running", "", ["OK"]) }
            return
        }
        busy = true
        let includePrereleases = self.includePrereleases
        fetchReleases(page: 1, collected: [], includePrereleases: includePrereleases,
                      userInitiated: userInitiated)
    }

    private func fetchReleases(page: Int, collected: [Release], includePrereleases: Bool,
                               userInitiated: Bool) {
        let url = includePrereleases ? URL(string: Updater.listURL + String(page))! : Updater.latestURL
        var request = URLRequest(url: url,
                                 cachePolicy: .reloadIgnoringLocalCacheData,
                                 timeoutInterval: 30)
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue("AsciiWorld/\(Updater.currentVersion)", forHTTPHeaderField: "User-Agent")

        URLSession.shared.dataTask(with: request) { [weak self] data, response, error in
            DispatchQueue.main.async {
                guard let self = self else { return }
                do {
                    guard self.includePrereleases == includePrereleases else {
                        throw Failure("The update channel changed during the check. Please check again.")
                    }
                    if let error = error { throw error }
                    let status = (response as? HTTPURLResponse)?.statusCode ?? 0
                    if status == 404 { throw Failure("No published release was found on GitHub.") }
                    guard status == 200, let data = data else {
                        throw Failure("GitHub answered with status \(status). Try again later.")
                    }
                    if includePrereleases {
                        let releases = try JSONDecoder().decode([Release].self, from: data)
                        let all = collected + releases
                        if releases.count == 100 {
                            self.fetchReleases(page: page + 1, collected: all,
                                               includePrereleases: true, userInitiated: userInitiated)
                        } else if let release = self.newestRelease(all, includePrereleases: true) {
                            self.handle(release, userInitiated: userInitiated)
                        } else {
                            throw Failure("No compatible published release was found on GitHub.")
                        }
                    } else {
                        let release = try JSONDecoder().decode(Release.self, from: data)
                        guard self.newestRelease([release], includePrereleases: false) != nil else {
                            throw Failure("The latest release has an invalid version or release status.")
                        }
                        self.handle(release, userInitiated: userInitiated)
                    }
                } catch {
                    self.finish(error, userInitiated: userInitiated)
                }
            }
        }.resume()
    }

    private func newestRelease(_ releases: [Release], includePrereleases: Bool) -> Release? {
        var newest: (release: Release, version: Version)?
        for release in releases where !release.draft && (includePrereleases || !release.prerelease) {
            guard let version = Version(release.version),
                  release.prerelease == (version.beta != nil) else {
                NSLog("Ascii World update: ignoring incompatible release %@", release.tag_name)
                continue
            }
            if newest == nil || newest!.version < version {
                newest = (release, version)
            }
        }
        return newest?.release
    }

    private func handle(_ release: Release, userInitiated: Bool) {
        guard let latest = Version(release.version),
              let current = Version(Updater.currentVersion) else {
            finish(Failure("Couldn't read the version number \"\(release.tag_name)\"."),
                   userInitiated: userInitiated)
            return
        }
        guard current < latest else {
            busy = false
            if userInitiated {
                _ = ask("You're up to date",
                        "No newer version is available on the selected update channel.", ["OK"])
            }
            return
        }
        // Don't download a broken release over and over in the background.
        if !userInitiated && failedVersions.contains(release.version) {
            busy = false
            return
        }

        do {
            try checkCanReplaceApp()
            guard let asset = release.assets.first(where: { $0.name == Updater.assetName }) else {
                throw Failure("Release \(release.tag_name) has no \(Updater.assetName).")
            }
            guard let digest = asset.digest, digest.hasPrefix("sha256:") else {
                throw Failure("GitHub gave no checksum for the download, so it can't be verified.")
            }
            if userInitiated && !ask("Ascii World \(release.version) is available",
                                     "You have \(Updater.currentVersion). The app will restart.",
                                     ["Install", "Later"]) {
                busy = false
                return
            }
            download(asset.browser_download_url, sha256: String(digest.dropFirst(7)),
                     version: release.version, userInitiated: userInitiated)
        } catch {
            failedVersions.insert(release.version)
            finish(error, userInitiated: userInitiated)
        }
    }

    private func checkCanReplaceApp() throws {
        let path = Bundle.main.bundlePath
        let parent = Bundle.main.bundleURL.deletingLastPathComponent().path
        if !path.hasSuffix(".app") || path.hasPrefix("/Volumes/")
            || path.contains("/AppTranslocation/") {
            throw Failure("Move Ascii World to the Applications folder and open it from there.")
        }
        if !FileManager.default.isWritableFile(atPath: parent) {
            throw Failure("Your account can't write to the folder that contains the app.")
        }
    }

    private func download(_ url: URL, sha256: String, version: String, userInitiated: Bool) {
        URLSession.shared.downloadTask(with: url) { [weak self] file, response, error in
            guard let self = self else { return }
            let manager = FileManager.default
            let work = manager.temporaryDirectory
                .appendingPathComponent("AsciiWorldUpdate-\(UUID().uuidString)")
            defer { try? manager.removeItem(at: work) }

            // This runs on a background queue, so the animation keeps going.
            do {
                if let error = error { throw error }
                guard let file = file,
                      (response as? HTTPURLResponse)?.statusCode == 200 else {
                    throw Failure("The download failed.")
                }
                try manager.createDirectory(at: work, withIntermediateDirectories: true)
                // The downloaded file is deleted when this closure returns, so move it now.
                let image = work.appendingPathComponent(Updater.assetName)
                try manager.moveItem(at: file, to: image)
                try self.install(image, sha256: sha256, version: version, work: work)
                DispatchQueue.main.async { self.relaunch() }
            } catch {
                DispatchQueue.main.async {
                    self.failedVersions.insert(version)
                    self.finish(error, userInitiated: userInitiated)
                }
            }
        }.resume()
    }

    private func install(_ image: URL, sha256: String, version: String, work: URL) throws {
        let contents = try Data(contentsOf: image)
        let actual = SHA256.hash(data: contents).map { String(format: "%02x", $0) }.joined()
        guard actual == sha256.lowercased() else {
            throw Failure("The download doesn't match GitHub's checksum.")
        }

        let manager = FileManager.default
        let mount = work.appendingPathComponent("mount")
        try manager.createDirectory(at: mount, withIntermediateDirectories: true)
        try run("/usr/bin/hdiutil", ["attach", image.path, "-nobrowse", "-readonly",
                                     "-mountpoint", mount.path])
        defer { try? run("/usr/bin/hdiutil", ["detach", mount.path, "-force"]) }

        // Stage the new app on the same disk as the old one, then swap them.
        let target = Bundle.main.bundleURL
        let staging = try manager.url(for: .itemReplacementDirectory, in: .userDomainMask,
                                      appropriateFor: target, create: true)
        defer { try? manager.removeItem(at: staging) }
        let staged = staging.appendingPathComponent(target.lastPathComponent)
        try run("/usr/bin/ditto",
                [mount.appendingPathComponent("Ascii World.app").path, staged.path])

        // The signature check catches a damaged app. It doesn't prove who built it.
        try run("/usr/bin/codesign", ["--verify", "--deep", "--strict", staged.path])
        let info = NSDictionary(
            contentsOf: staged.appendingPathComponent("Contents/Info.plist"))
        let appVersion = info?["AsciiWorldReleaseVersion"] as? String ??
            info?["CFBundleShortVersionString"] as? String
        let baseVersion = String(version.split(separator: "-", maxSplits: 1)[0])
        guard info?["CFBundleIdentifier"] as? String == Bundle.main.bundleIdentifier,
              appVersion == version,
              info?["CFBundleShortVersionString"] as? String == baseVersion else {
            throw Failure("The downloaded app has the wrong identifier or version.")
        }

        _ = try manager.replaceItemAt(target, withItemAt: staged)
    }

    private func run(_ tool: String, _ arguments: [String]) throws {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: tool)
        process.arguments = arguments
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        try process.run()
        process.waitUntilExit()
        if process.terminationStatus != 0 {
            let name = URL(fileURLWithPath: tool).lastPathComponent
            throw Failure("\(name) failed with code \(process.terminationStatus).")
        }
    }

    // A small shell waits for this copy to quit, then opens the new one.
    private func relaunch() {
        willRelaunch()
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/sh")
        process.arguments = [
            "-c", "while kill -0 \"$1\" 2>/dev/null; do sleep 0.2; done; open \"$2\"",
            "sh", String(ProcessInfo.processInfo.processIdentifier), Bundle.main.bundlePath
        ]
        do {
            try process.run()
            NSApp.terminate(nil)
        } catch {
            _ = ask("Update installed", "Quit and reopen Ascii World to use it.", ["OK"])
            busy = false
        }
    }

    private func finish(_ error: Error, userInitiated: Bool) {
        busy = false
        NSLog("Ascii World update: %@", error.localizedDescription)
        guard userInitiated else { return }
        if !ask("Couldn't update", error.localizedDescription, ["OK", "Open Releases Page"]) {
            NSWorkspace.shared.open(Updater.releasesPage)
        }
    }

    // True if the first button was chosen.
    private func ask(_ title: String, _ message: String, _ buttons: [String]) -> Bool {
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = message
        buttons.forEach { _ = alert.addButton(withTitle: $0) }
        NSApp.activate(ignoringOtherApps: true)
        return alert.runModal() == .alertFirstButtonReturn
    }
}