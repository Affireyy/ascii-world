func require(_ condition: @autoclosure () -> Bool, _ message: String) {
    if !condition() { fatalError(message) }
}

private extension Updater {
    static func checkReleaseSelection() throws {
        func version(_ text: String) -> Version {
            guard let parsed = Version(text) else { fatalError("Invalid test version: \(text)") }
            return parsed
        }
        require(version("1.4.1") < version("1.4.2-beta.1"), "A newer beta must follow stable")
        require(version("1.4.2-beta.1") < version("1.4.2-beta.2"), "Beta numbers must sort numerically")
        require(version("1.4.2-beta.9") < version("1.4.2-beta.10"), "Beta numbers are not strings")
        require(version("1.4.2-beta.10") < version("1.4.2"), "The final release must follow its betas")
        require(version("1.4") == version("1.4.0"), "Missing numeric components must equal zero")
        for invalid in ["", "1..2", "-1.0", "1.2-beta.0", "1.2-beta.x", "1.2-rc.1", "1.2-beta.1.2"] {
            require(Version(invalid) == nil, "Malformed versions must be rejected")
        }

        let json = """
        [
          {"tag_name":"v1.4.2-beta.2","draft":false,"prerelease":true,"assets":[]},
          {"tag_name":"1.4.2-beta.11","draft":true,"prerelease":true,"assets":[]},
          {"tag_name":"1.4.2-beta.3","draft":false,"prerelease":true,"assets":[]},
          {"tag_name":"1.4.1","draft":false,"prerelease":false,"assets":[]},
          {"tag_name":"1.4.3-rc.1","draft":false,"prerelease":true,"assets":[]},
          {"tag_name":"1.9.0","draft":false,"prerelease":true,"assets":[]}
        ]
        """
        let releases = try JSONDecoder().decode([Release].self, from: Data(json.utf8))
        let updater = Updater()
        require(updater.newestRelease(releases, includePrereleases: true)?.tag_name == "1.4.2-beta.3",
                "Prerelease channel must ignore drafts and incompatible tags")
        require(updater.newestRelease(releases, includePrereleases: false)?.tag_name == "1.4.1",
                "Stable channel must exclude prereleases")
        let final = try JSONDecoder().decode(Release.self, from: Data(
            #"{"tag_name":"1.4.2","draft":false,"prerelease":false,"assets":[]}"#.utf8))
        require(updater.newestRelease(releases + [final], includePrereleases: true)?.tag_name == "1.4.2",
                "Final releases must take precedence over their betas")
        require(updater.newestRelease([], includePrereleases: true) == nil,
                "An empty release list must not invent an update")
    }
}

try Updater.checkReleaseSelection()
print("Updater version and release selection checks passed")
