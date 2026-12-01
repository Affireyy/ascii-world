// Automatic updates from GitHub Releases.
import AppKit
import CryptoKit

final class Updater {
    private static let latestURL = URL(
        string: "https://api.github.com/repos/affireyy/ascii-world/releases/latest")!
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

        var version: String {
            tag_name.hasPrefix("v") ? String(tag_name.dropFirst()) : tag_name
        }
    }

    private struct Failure: LocalizedError {
        let errorDescription: String?
        init(_ message: String) { errorDescription = message }
    }

    static var currentVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0"
    }

    // Called just before the app quits to restart into a new version.
    var willRelaunch: () -> Void = {}

    // These are only touched on the main thread.
    private var busy = false
    private var failedVersions: Set<String> = []
    private var timer: Timer?

    var isAutomatic: Bool {
        get { UserDefaults.standard.object(forKey: "autoUpdate") as? Bool ?? true }
        set { UserDefaults.standard.set(newValue, forKey: "autoUpdate") }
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

        var request = URLRequest(url: Updater.latestURL,
                                 cachePolicy: .reloadIgnoringLocalCacheData,
                                 timeoutInterval: 30)
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue("AsciiWorld/\(Updater.currentVersion)", forHTTPHeaderField: "User-Agent")

        URLSession.shared.dataTask(with: request) { [weak self] data, response, error in
            DispatchQueue.main.async {
                guard let self = self else { return }
                do {
                    if let error = error { throw error }
                    let status = (response as? HTTPURLResponse)?.statusCode ?? 0
                    if status == 404 { throw Failure("No published release was found on GitHub.") }
                    guard status == 200, let data = data else {
                        throw Failure("GitHub answered with status \(status). Try again later.")
                    }
                    let release = try JSONDecoder().decode(Release.self, from: data)
                    self.handle(release, userInitiated: userInitiated)
                } catch {
                    self.finish(error, userInitiated: userInitiated)
                }
            }
        }.resume()
    }

    private func handle(_ release: Release, userInitiated: Bool) {
        guard let latest = numbers(release.version),
              let current = numbers(Updater.currentVersion) else {
            finish(Failure("Couldn't read the version number \"\(release.tag_name)\"."),
                   userInitiated: userInitiated)
            return
        }
        guard isNewer(latest, than: current) else {
            busy = false
            if userInitiated {
                _ = ask("You're up to date",
                        "Ascii World \(Updater.currentVersion) is the newest version.", ["OK"])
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

    // "1.10.0" becomes [1, 10, 0]. Anything else is rejected.
    private func numbers(_ version: String) -> [Int]? {
        let parts = version.split(separator: ".", omittingEmptySubsequences: false)
        let values = parts.compactMap { Int($0) }
        return !values.isEmpty && values.count == parts.count ? values : nil
    }

    private func isNewer(_ a: [Int], than b: [Int]) -> Bool {
        for i in 0..<max(a.count, b.count) {
            let left = i < a.count ? a[i] : 0
            let right = i < b.count ? b[i] : 0
            if left != right { return left > right }
        }
        return false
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
        guard info?["CFBundleIdentifier"] as? String == Bundle.main.bundleIdentifier,
              info?["CFBundleShortVersionString"] as? String == version else {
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