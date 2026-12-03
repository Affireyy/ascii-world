func require(_ condition: @autoclosure () -> Bool, _ message: String) {
    if !condition() { fatalError(message) }
}

func windowInfo(_ rect: CGRect, pid: Int = 123, layer: Int = 0, alpha: Double = 1) -> [String: Any] {
    [
        kCGWindowOwnerPID as String: pid,
        kCGWindowLayer as String: layer,
        kCGWindowAlpha as String: alpha,
        kCGWindowBounds as String: [
            "X": rect.origin.x, "Y": rect.origin.y,
            "Width": rect.width, "Height": rect.height
        ]
    ]
}

func checkJapaneseLandscape() {
    for (width, height) in [(20, 15), (20, 100), (50, 80), (150, 50), (300, 20)] {
        let scene = Wallpaper.japaneseLandscape.makeScene(cols: width, rows: height, aspect: 1.8)
        guard let landscape = scene as? JapaneseLandscape else { fatalError("Wrong landscape scene") }
        scene.step(0)
        require(landscape.mode == Theme.auto.resolved, "Default landscape sky must follow the clock")
        for theme in [Theme.day, .dusk, .night] {
            scene.apply(option: theme.rawValue, animated: false)
            scene.step(0)
            require(landscape.mode == theme, "Landscape must use the selected sky")
            require(scene.chars.contains { $0 != 32 }, "Landscape must be visible while paused")
            require(scene.chars.allSatisfy { $0 < 128 }, "Landscape must use ASCII characters")
            require(scene.colors.allSatisfy { Int($0) < scene.inks.count }, "Landscape colors must be valid")
        }
        let first = scene.chars
        for _ in 0..<28 {
            scene.step(0.5)
            landscape.checkBuildingOcclusion()
        }
        require(scene.chars != first, "Landscape must animate")
        scene.plant()
        scene.step(0)
        require(landscape.mode == .night, "Restart must preserve the selected sky")
    }

}

func checkWeather() {
        let service = WeatherService.shared
        require(service.mode == .off, "Weather must be off by default")
        let frozenRain = WeatherService.weather(code: 63, temperature: -2, cover: 0.9, speed: 20, direction: 270)
        require(frozenRain.rain == 0 && frozenRain.snow > 0 && frozenRain.wind > 0,
                "Below-freezing rain must become snow and a west wind must blow right")
        let storm = WeatherService.weather(code: 95, temperature: 15, cover: 0.2, speed: 0, direction: 0)
        require(storm.thunder && storm.rain > 0 && storm.cloud == 1, "Thunderstorm codes must produce a storm")
        let clear = WeatherService.weather(code: 0, temperature: 20, cover: 0, speed: 0, direction: 0)
        require(!clear.thunder && clear.rain == 0 && clear.snow == 0 && clear.cloud == 0,
                "Clear weather must have no precipitation or overcast")

        for mode in [WeatherMode.rain, .snow, .thunder] {
            service.mode = mode
            for wallpaper in [Wallpaper.garden, .japaneseLandscape] {
                for (width, height) in [(20, 15), (150, 50)] {
                    let scene = wallpaper.makeScene(cols: width, rows: height, aspect: 1.8)
                    for _ in 0..<40 { scene.step(0.5) }
                    require(scene.gloom > 0.3, "Weather must darken both garden skies")
                    require(scene.chars.contains { $0 != 32 }, "Weather must leave the scene visible")
                    require(scene.chars.allSatisfy { $0 < 128 }, "Weather must use ASCII")
                    require(scene.colors.allSatisfy { Int($0) < scene.inks.count }, "Weather colors must be valid")
                    let weatherBase = scene.inks.count - 7
                    let precipitation = mode == .snow ? [weatherBase + 2, weatherBase + 3] : [weatherBase, weatherBase + 1]
                    require(scene.chars.indices.contains { scene.chars[$0] != 32 && precipitation.contains(Int(scene.colors[$0])) },
                            "Selected weather must draw precipitation")
                }
            }
        }
        service.mode = .off
        let scene = Garden(cols: 150, rows: 50)
        for _ in 0..<20 { scene.step(0.5) }
        require(scene.gloom == 0 && scene.flash == 0, "Off mode must not add weather")
}

func checkWeatherRequests() {
    let defaults = UserDefaults.standard
    let keys = ["weatherMode", "weatherCityLat", "weatherCityLon", "weatherCityName"]
    let saved = keys.map { defaults.object(forKey: $0) }
    defer {
        for (key, value) in zip(keys, saved) {
            if let value = value { defaults.set(value, forKey: key) }
            else { defaults.removeObject(forKey: key) }
        }
    }
    for key in keys { defaults.removeObject(forKey: key) }
    var requests: [(URL, ([String: Any]?) -> Void)] = []
    let service = WeatherService { url, completion in requests.append((url, completion)) }
    service.mode = .live
    require(requests.isEmpty, "Inactive live weather must not make requests")
    service.setActive(true)
    require(requests.count == 1, "Live weather must start a location lookup")
    var cityFound = false
    service.setCity("A & B") { cityFound = $0 }
    require(requests.count == 2, "Setting a city must request geocoding")
    let query = URLComponents(url: requests[1].0, resolvingAgainstBaseURL: false)?.queryItems
    require(query?.first(where: { $0.name == "name" })?.value == "A & B",
            "City names must be encoded as a single query value")
    requests[0].1(["latitude": 10, "longitude": 20, "city": "Old"])
    require(requests.count == 2, "A stale location lookup must not trigger a forecast")
    requests[1].1(["results": [["latitude": 30, "longitude": 40, "name": "New", "country": "Test"]]])
    require(cityFound && requests.count == 3 && requests[2].0.host == "api.open-meteo.com",
            "A selected city must trigger its forecast")
    requests[2].1(["current": ["temperature_2m": 10, "weather_code": 63, "cloud_cover": 90,
                                "wind_speed_10m": 10, "wind_direction_10m": 270]])
    require(service.current.rain > 0 && service.summary.contains("New"),
            "A successful forecast must update the weather and location")
    service.setActive(false)
    service.setActive(true)
    require(requests.count == 3, "Resuming must reuse a fresh forecast")
    service.refresh(force: true)
    require(requests.count == 4, "A forced refresh must request a forecast")
    service.mode = .off
    requests[3].1(["current": ["temperature_2m": 20, "weather_code": 0]])
    require(service.current.rain == 0 && service.summary.contains("New"),
            "A stale forecast must not update weather after switching off")
    service.setActive(false)
}

func checkWallpaperAppearance() {
    let defaults = UserDefaults.standard
    let previous = defaults.object(forKey: "wallpaperAppearance")
    let appAppearance = NSApp.appearance
    defer {
        NSApp.appearance = appAppearance
        if let previous = previous { defaults.set(previous, forKey: "wallpaperAppearance") }
        else { defaults.removeObject(forKey: "wallpaperAppearance") }
        NotificationCenter.default.post(name: .wallpaperAppearanceChanged, object: nil)
    }

    defaults.removeObject(forKey: "wallpaperAppearance")
    require(WallpaperAppearance.selected == .dark, "Existing installations must retain the dark appearance")
    let pastel = rgb(0xBDE0FE).components!
    let vibrantPastel = lightInk(rgb(0xBDE0FE)).components!
    let oldSaturation = (pastel[2] - pastel[0]) / pastel[2]
    let newSaturation = (vibrantPastel[2] - vibrantPastel[0]) / vibrantPastel[2]
    require(newSaturation > oldSaturation * 1.4, "Light mode must make pastel colors more saturated")
    let oldHue = (pastel[1] - pastel[0]) / (pastel[2] - pastel[0])
    let newHue = (vibrantPastel[1] - vibrantPastel[0]) / (vibrantPastel[2] - vibrantPastel[0])
    require(abs(oldHue - newHue) < 0.001, "Light mode must preserve the original hue")
    let red = lightInk(rgb(0xFF5C8A)).components!
    require(red[0] > 0.65, "Light mode must brighten saturated colors")
    let gray = lightInk(rgb(0x999999)).components!
    require(abs(gray[0] - gray[1]) < 0.001 && abs(gray[1] - gray[2]) < 0.001,
            "Monochrome palettes must remain neutral")
    for wallpaper in Wallpaper.allCases {
        let view = WallpaperView(frame: NSRect(x: 0, y: 0, width: 800, height: 450),
                                 topInset: 24, wallpaper: wallpaper, option: wallpaper.options[0], still: true)
        let originalCanvas = view.canvas!
        let originalInks = originalCanvas.inks
        require(!originalCanvas.lightBackground, "Dark appearance must retain the original background")
        defaults.set(WallpaperAppearance.light.rawValue, forKey: "wallpaperAppearance")
        NotificationCenter.default.post(name: .wallpaperAppearanceChanged, object: nil)
        require(view.canvas === originalCanvas && originalCanvas.lightBackground == !wallpaper.usesWeather,
                "Appearance changes must preserve scenes and only affect black-background wallpapers")
        require(originalCanvas.inks == originalInks, "Light appearance must not alter the scene palette")
        if !wallpaper.usesWeather {
            let background = view.backgroundComponents()
            require(background != nil && background![0] > 0.9, "Light backgrounds must be bright")
            for option in wallpaper.options {
                originalCanvas.apply(option: option, animated: false)
                originalCanvas.step(0)
                for ink in originalCanvas.inks {
                    let c = lightInk(ink).components!
                    func linear(_ value: CGFloat) -> CGFloat {
                        value <= 0.04045 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4)
                    }
                    let l = 0.2126 * linear(c[0]) + 0.7152 * linear(c[1]) + 0.0722 * linear(c[2])
                    require((0.91 + 0.05) / (l + 0.05) >= 3, "Light-mode colors must contrast with the background")
                }
            }
            if wallpaper == .blackHole {
                require(originalCanvas.colors.indices.contains {
                    originalCanvas.chars[$0] != 32 && Int(originalCanvas.colors[$0]) == palette.count + 7
                }, "The black hole shadow must remain visible on a light background")
            }
        }
        defaults.set(WallpaperAppearance.dark.rawValue, forKey: "wallpaperAppearance")
        NotificationCenter.default.post(name: .wallpaperAppearanceChanged, object: nil)
        require(!originalCanvas.lightBackground, "Switching back must immediately restore the dark appearance")
    }

    NSApp.appearance = NSAppearance(named: .darkAqua)
    defaults.set(WallpaperAppearance.system.rawValue, forKey: "wallpaperAppearance")
    let view = WallpaperView(frame: NSRect(x: 0, y: 0, width: 800, height: 450),
                             topInset: 24, wallpaper: .bloom, option: Wallpaper.bloom.options[0], still: true)
    require(!view.canvas.lightBackground, "System mode must follow dark macOS appearance")
    NSApp.appearance = NSAppearance(named: .aqua)
    require(view.canvas.lightBackground, "System mode must respond to a light appearance while paused")
    NSApp.appearance = NSAppearance(named: .darkAqua)
    require(!view.canvas.lightBackground, "System mode must respond to a dark appearance while paused")
}

func checkLandscapeView() {
    let view = WallpaperView(frame: NSRect(x: 0, y: 0, width: 800, height: 450),
                             topInset: 24, wallpaper: .japaneseLandscape,
                             option: Theme.day.rawValue, still: true)
    view.checkLandscapeSky(.day)
    view.apply(option: Theme.night.rawValue, animated: false)
    view.checkLandscapeSky(.night)

    JapaneseLandscape(cols: 150, rows: 50).checkComposition()
}

private extension StarrySky {
    func checkAnimation() {
        require(chars.prefix(cols).allSatisfy { $0 == 32 }, "Stars must not occupy the menu strip")
        for option in StarColor.allCases {
            apply(option: option.rawValue, animated: false)
            step(0)
            require(tint == option.colors, "The selected star palette must apply while paused")
            require(chars.contains { $0 != 32 }, "The starfield must remain visible while paused")
            require(chars.allSatisfy { $0 < 128 }, "Stars must use ASCII")
            require(colors.allSatisfy { Int($0) < inks.count }, "Star colors must be valid")
        }
        nextShot = 0
        step(0)
        require(!meteors.isEmpty, "A scheduled shooting star must appear")
        nextShower = 0
        step(0.5)
        require(showerLeft > 0, "A scheduled meteor shower must begin")
        plant()
        require(time == 0 && nextShot == 2 && nextShower >= 30 && nextShower <= 60 &&
                meteors.isEmpty && showerLeft == 0, "Restart must reset the starfield animation")
        require(tint == StarColor.confetti.colors, "Restart must preserve the selected palette")
        for _ in 0..<28 { step(0.5) }
        require(chars.prefix(cols).allSatisfy { $0 == 32 }, "Animation must keep the menu strip empty")
    }
}

private extension JapaneseLandscape {
    func checkBuildingOcclusion() {
        require(solid.indices.allSatisfy { !solid[$0] || chars[$0] == baseChars[$0] },
                "Animated details must not overwrite the building")
        require(sparkles.allSatisfy { baseChars.indices.contains($0.index) },
                "Blossom sparkles must stay inside the canvas")
    }

    func checkComposition() {
        let pink = [26, 7, 0, 6, palette.count + 12].map(UInt8.init)
        let leftBlooms = baseColors.indices.filter {
            $0 % cols < cols / 3 && baseChars[$0] != 32 && pink.contains(baseColors[$0])
        }.count
        let rightBlooms = baseColors.indices.filter {
            $0 % cols >= cols * 2 / 3 && baseChars[$0] != 32 && pink.contains(baseColors[$0])
        }.count
        require(leftBlooms > 100 && rightBlooms > 100, "Both trees must have large blossom canopies")
        require(solid.filter { $0 }.count > 300, "The central building must be substantial")
        let leftBuilding = solid.indices.filter { $0 % cols < cols / 2 && solid[$0] }.count
        let rightBuilding = solid.indices.filter { $0 % cols >= cols / 2 && solid[$0] }.count
        require(rightBuilding > leftBuilding * 2, "The building must be positioned to the right of center")
    }
}

private extension WallpaperView {
    func backgroundComponents() -> [CGFloat]? {
        guard let color = backdrop.gradient.colors?.first else { return nil }
        return (color as! CGColor).components
    }

    func checkLandscapeSky(_ expected: Theme) {
        require((canvas as? JapaneseLandscape)?.mode == expected && shownSky == expected,
                "Landscape and backdrop must use the chosen sky")
    }
}

private extension AppDelegate {
    func checkMenuSettings() {
        let defaults = UserDefaults.standard
        let keys = ["wallpaper", "includePrereleases", "hiddenMenuWallpapers", "wallpaperAppearance"] + Wallpaper.allCases.map(\.defaultsKey)
        let previous = keys.map { defaults.object(forKey: $0) }
        defer {
            for (key, value) in zip(keys, previous) {
                if let value = value {
                    defaults.set(value, forKey: key)
                } else {
                    defaults.removeObject(forKey: key)
                }
            }
            NSStatusBar.system.removeStatusItem(statusItem)
        }

        defaults.removeObject(forKey: "includePrereleases")
        defaults.removeObject(forKey: "hiddenMenuWallpapers")
        buildMenu()
        pickWallpaper(wallpaperItems[.garden]!)
        require(statusItem.menu?.item(withTitle: "Weather") == nil, "Weather must not be a top-level menu")
        guard let weatherMenu = optionsItem.submenu?.item(withTitle: "Weather")?.submenu,
              let rainItem = weatherModeItems[.rain], let offItem = weatherModeItems[.off] else {
            fatalError("Garden options must include weather modes")
        }
        require(weatherMenu.item(withTitle: "Set City...") != nil &&
                weatherMenu.item(withTitle: "Use My Location") != nil,
                "Weather menu must provide location controls")
        pickWeatherMode(rainItem)
        require(WeatherService.shared.mode == .rain && rainItem.state == .on,
                "Weather menu must persist and check the selected mode")
        pickWallpaper(wallpaperItems[.japaneseLandscape]!)
        require(optionsItem.submenu?.item(withTitle: "Weather")?.submenu == weatherMenu && rainItem.state == .on,
                "Both gardens must share the selected weather")
        pickWallpaper(wallpaperItems[.bloom]!)
        require(optionsItem.submenu?.item(withTitle: "Weather") == nil,
                "Other wallpapers must not show weather options")
        pickWallpaper(wallpaperItems[.garden]!)
        pickWeatherMode(offItem)
        require(WeatherService.shared.mode == .off && offItem.state == .on,
                "Weather menu must allow turning weather off")
        #if CONTROL_PANEL
        let desktopSize = CGSize(width: 1470, height: 956)
        let previewView = PreviewSceneView(wallpaper: .garden, desktopSize: desktopSize, topInset: 38)
        for width in [735.0, 1000.0] {
            previewView.frame = CGRect(x: 0, y: 0, width: width,
                                       height: width * desktopSize.height / desktopSize.width)
            previewView.layout()
            require(abs(previewView.scene.bounds.width - desktopSize.width) < 0.001 &&
                    abs(previewView.scene.bounds.height - desktopSize.height) < 0.001 &&
                    previewView.scene.frame.size == previewView.bounds.size,
                    "Preview must scale the full desktop scene to the browser")
        }
        require(previewView.scene.canvas.cols > 150 && previewView.scene.canvas.rows > 50,
                "Preview must use desktop-sized scene detail")
        previewView.update(wallpaper: .starrySky, playing: false)
        require(previewView.scene.wallpaper == .starrySky, "Preview must change scenes when browsing")
        defaults.set(Theme.day.rawValue, forKey: Wallpaper.japaneseLandscape.defaultsKey)
        previewView.update(wallpaper: .japaneseLandscape, playing: false)
        require((previewView.scene.canvas as? JapaneseLandscape)?.mode == .day,
                "Preview must use the saved wallpaper option")
        defaults.set(Theme.night.rawValue, forKey: Wallpaper.japaneseLandscape.defaultsKey)
        previewView.update(wallpaper: .japaneseLandscape, playing: false)
        require((previewView.scene.canvas as? JapaneseLandscape)?.mode == .night,
                "Preview must refresh when the saved option changes")
        guard let panel = controlPanel else { fatalError("Control panel must be installed") }
        require(panel.appearanceOptions.map(\.title) == WallpaperAppearance.allCases.map(\.rawValue),
                "Panel must show all appearance options")
        panel.perform(panel.appearanceOptions.first { $0.title == WallpaperAppearance.light.rawValue })
        require(WallpaperAppearance.selected == .light && appearanceItems[.light]?.state == .on,
                "Panel must persist and check the selected appearance")
        panel.perform(panel.appearanceOptions.first { $0.title == WallpaperAppearance.dark.rawValue })
        require(panel.options.map(\.title) == Wallpaper.garden.options &&
                panel.weatherOptions.map(\.title) == WeatherMode.allCases.map(\.rawValue) &&
                panel.weatherAction("setWeatherCity") != nil && panel.weatherAction("useMyLocation") != nil,
                "Panel must show separate sky and weather controls for the selected garden")
        panel.perform(panel.weatherOptions.first { $0.title == WeatherMode.snow.rawValue })
        require(WeatherService.shared.mode == .snow && panel.weatherOptions.first { $0.state == .on }?.title == WeatherMode.snow.rawValue,
                "Panel weather controls must dispatch the shared menu action")
        panel.perform(panel.weatherOptions.first { $0.title == WeatherMode.off.rawValue })
        let initiallySelected = wallpaper
        panel.preview = .garden
        panel.advancePreview(-1)
        require(panel.preview == Wallpaper.allCases.last && panel.previewDirection == -1,
                "Previous preview must wrap around and slide backwards")
        panel.advancePreview(1)
        panel.advancePreview(1)
        require(panel.preview == .bloom && panel.previewDirection == 1 && wallpaper == initiallySelected,
                "Browsing previews must not change the applied wallpaper")
        for choice in Wallpaper.allCases { panel.setVisible(choice, false) }
        require(wallpaperItems.values.allSatisfy(\.isHidden), "All menu wallpapers can be hidden")
        panel.preview = .starrySky
        panel.applyPreview()
        require(wallpaper == .starrySky && panel.selected == .starrySky,
                "The gallery must select wallpapers hidden from the menu")
        panel.setVisible(.garden, true)
        require(wallpaperItems[.garden]?.isHidden == false && wallpaperItems[.bloom]?.isHidden == true,
                "Menu visibility must update individual wallpapers")
        require(defaults.stringArray(forKey: "hiddenMenuWallpapers")?.contains(Wallpaper.bloom.rawValue) == true,
                "Hidden wallpapers must be persisted")
        require(panel.options.map(\.title) == Wallpaper.starrySky.options,
                "The panel must follow the selected wallpaper options")
        require(panel.weatherOptions.isEmpty && panel.weatherStatus == nil,
                "Panel weather controls must be hidden for other wallpapers")
        panel.perform(panel.options.last)
        require(Wallpaper.starrySky.savedOption == Wallpaper.starrySky.options.last,
                "Panel options must use the existing menu action")
        #endif
        require(!updater.includePrereleases, "Prereleases must be opt-in by default")
        require(cpuUsageItem.isHidden && memoryUsageItem.isHidden,
                "Usage must be hidden when prereleases are disabled")
        menuWillOpen(statusItem.menu!)
        require(usageTimer == nil, "Disabled usage must not start a timer")
        togglePrereleases()
        require(updater.includePrereleases && prereleaseItem.state == .on,
                "The menu must enable and persist prereleases")
        require(!cpuUsageItem.isHidden && !memoryUsageItem.isHidden,
                "Usage must appear when prereleases are enabled")
        menuWillOpen(statusItem.menu!)
        require(usageTimer != nil && previousUsage != nil && memoryUsageItem.title.hasPrefix("Memory: "),
                "Opening the menu must begin sampling process usage")
        require(cpuUsageItem.title == "CPU: Measuring...", "The first sample must not invent a CPU rate")
        let deadline = Date(timeIntervalSinceNow: 2)
        while cpuUsageItem.title == "CPU: Measuring..." && Date() < deadline {
            _ = RunLoop.current.run(mode: .eventTracking, before: deadline)
        }
        require(cpuUsageItem.title.hasSuffix("%"), "The menu tracking timer must update CPU usage")
        menuDidClose(statusItem.menu!)
        require(usageTimer == nil && previousUsage == nil, "Closing the menu must stop usage sampling")
        require(Updater().includePrereleases, "The prerelease choice must survive a new updater")
        togglePrereleases()
        require(!updater.includePrereleases && prereleaseItem.state == .off,
                "The menu must allow returning to the stable channel")
        require(cpuUsageItem.isHidden && memoryUsageItem.isHidden,
                "Returning to the stable channel must hide usage")
        for choice in Wallpaper.allCases {
            pickWallpaper(wallpaperItems[choice]!)
            let submenu = optionsItem.submenu!
            let styleItems = Array(submenu.items.prefix(choice.options.count))
            require(styleItems.map(\.title) == choice.options, "Options must match the selected wallpaper")
            require((submenu.item(withTitle: "Weather") != nil) == choice.usesWeather,
                    "Weather must appear only in the two garden option menus")
            require(wallpaperItems[choice]?.state == .on, "Selected wallpaper must be checked")
            let option = choice.options.last!
            pickOption(styleItems.last!)
            require(choice.savedOption == option, "Menu selection must persist its wallpaper option")
            require(submenu.items[choice.options.count - 1].state == .on, "Menu selection must update the checkmark")
            pickOption(submenu.items.first!)
            require(choice.savedOption == choice.options.first, "Menu option selection must update the model")
            require(submenu.items.first?.state == .on, "Menu option selection must update the checkmark")
        }
    }

    func checkPlaybackTimers() {
        let first = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 100, height: 100),
                             styleMask: .borderless, backing: .buffered, defer: false)
        let second = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 100, height: 100),
                              styleMask: .borderless, backing: .buffered, defer: false)
        require(first.windowNumber != second.windowNumber, "Test windows must have unique IDs")
        windows = [first, second]
        userPaused = false
        pauseInLowPower = false
        pauseWhenCovered = true
        coveredWindows = [first.windowNumber]
        updateAnimationTimer()
        require(timer != nil, "An uncovered display must keep animating")

        coveredWindows.insert(second.windowNumber)
        updateAnimationTimer()
        require(timer == nil, "All covered displays must stop the animation timer")

        coveredWindows.remove(first.windowNumber)
        updateAnimationTimer()
        require(timer != nil, "Uncovering a display must restart the animation timer")
        userPaused = true
        updatePlayback()
        require(timer == nil && coverageTimer == nil, "Manual pause must stop both timers")
        require(coveredWindows.isEmpty, "Manual pause must clear stale coverage")

        userPaused = false
        pauseWhenCovered = false
        coveredWindows = [first.windowNumber, second.windowNumber]
        updatePlayback()
        require(timer != nil && coverageTimer == nil, "Disabling coverage pause must resume animation")
        require(coveredWindows.isEmpty, "Disabling coverage pause must clear stale coverage")
        timer?.invalidate()
        timer = nil
        windows = []
    }
}

_ = NSApplication.shared
let previousWeatherMode = UserDefaults.standard.object(forKey: "weatherMode")
UserDefaults.standard.removeObject(forKey: "weatherMode")
checkWeather()
checkWeatherRequests()
checkWallpaperAppearance()
// Keep the remaining checks offline regardless of the user's saved preference.
UserDefaults.standard.set(WeatherMode.off.rawValue, forKey: "weatherMode")
defer {
    if let previousWeatherMode = previousWeatherMode {
        UserDefaults.standard.set(previousWeatherMode, forKey: "weatherMode")
    } else {
        UserDefaults.standard.removeObject(forKey: "weatherMode")
    }
}
let area = CGRect(x: -1600, y: 100, width: 1600, height: 900)
let otherPID: pid_t = 999
require(coversScreen(windowInfo(area), visible: area, ownPID: otherPID), "Full coverage should pause")
require(coversScreen(windowInfo(area.insetBy(dx: 2, dy: 2)), visible: area, ownPID: otherPID),
        "Two-point window-frame gaps should be tolerated")
require(!coversScreen(windowInfo(area.insetBy(dx: 3, dy: 3)), visible: area, ownPID: otherPID),
        "A window that does not cover the usable area must not pause")
require(!coversScreen(windowInfo(area, pid: Int(otherPID)), visible: area, ownPID: otherPID),
        "The app's own windows must not count")
require(!coversScreen(windowInfo(area, layer: -1), visible: area, ownPID: otherPID),
        "Desktop layers must not count")
require(!coversScreen(windowInfo(area, alpha: 0.5), visible: area, ownPID: otherPID),
        "Translucent windows must not count")
require(!coversScreen([:], visible: area, ownPID: otherPID), "Incomplete metadata must not count")

let canvas = Canvas(cols: 20, rows: 15)
canvas.put(0, 0, "X", 0)
let previous = canvas.chars
canvas.clear()
require(canvas.chars.allSatisfy { $0 == 32 }, "Clearing must empty every cell")
require(previous[0] == 88, "Clearing must preserve shared array snapshots")
AppDelegate().checkPlaybackTimers()
AppDelegate().checkMenuSettings()
private let usageStart = ProcessUsage(cpuNanoseconds: 1_000_000_000, footprint: 0, uptime: 10)
private let usageEnd = ProcessUsage(cpuNanoseconds: 4_000_000_000, footprint: 0, uptime: 12)
require(usageEnd.cpuPercent(since: usageStart) == 150,
        "CPU usage must account for multiple cores and elapsed time")
require(usageStart.cpuPercent(since: usageEnd) == nil,
        "Invalid samples must not produce a CPU rate")
checkJapaneseLandscape()
checkLandscapeView()
for (width, height) in [(20, 15), (50, 80), (150, 50), (300, 20)] {
    let scene = Wallpaper.starrySky.makeScene(cols: width, rows: height, aspect: 1.8)
    guard let sky = scene as? StarrySky else { fatalError("Wrong starry sky scene") }
    sky.checkAnimation()
}
print("Coverage, playback, canvas, menu settings and landscape checks passed")
