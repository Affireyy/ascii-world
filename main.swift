// Ascii World: live ASCII wallpapers for macOS.
import AppKit
import CoreText
import QuartzCore
import ServiceManagement
import Darwin

// MARK: - Colors

func rgb(_ hex: Int, _ alpha: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: alpha)
}

enum WallpaperAppearance: String, CaseIterable {
    case system = "System"
    case light = "Light"
    case dark = "Dark"

    static var selected: WallpaperAppearance {
        WallpaperAppearance(rawValue: UserDefaults.standard.string(forKey: "wallpaperAppearance") ?? "") ?? .dark
    }

    var isLight: Bool {
        switch self {
        case .light: return true
        case .dark: return false
        case .system:
            return NSApp.effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == .aqua
        }
    }
}

extension Notification.Name {
    static let wallpaperAppearanceChanged = Notification.Name("AsciiWorldWallpaperAppearanceChanged")
}

func lightInk(_ color: CGColor) -> CGColor {
    guard let components = color.converted(to: CGColorSpace(name: CGColorSpace.sRGB)!,
                                           intent: .defaultIntent, options: nil)?.components,
          components.count >= 4 else {
        NSLog("Ascii World: unable to convert wallpaper color for light appearance")
        return rgb(0x22252D)
    }
    let brightest = max(components[0], components[1], components[2])
    guard brightest > 0 else { return rgb(0x20242A) }
    let darkest = min(components[0], components[1], components[2])
    let spread = brightest - darkest
    let brightness = 0.18 + 0.52 * brightest
    let floor = brightness * (1 - min(1, 1.55 * spread / brightest))
    func channel(_ component: CGFloat) -> CGFloat {
        spread > 0 ? floor + (brightness - floor) * (component - darkest) / spread : brightness
    }
    let red = channel(components[0]), green = channel(components[1]), blue = channel(components[2])
    func linear(_ value: CGFloat) -> CGFloat {
        value <= 0.04045 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4)
    }
    func luminance(_ scale: CGFloat) -> CGFloat {
        0.2126 * linear(red * scale) + 0.7152 * linear(green * scale) + 0.0722 * linear(blue * scale)
    }
    var low: CGFloat = 0, high: CGFloat = 1
    if luminance(high) > 0.255 {
        for _ in 0..<12 {
            let mid = (low + high) / 2
            if luminance(mid) <= 0.255 { low = mid } else { high = mid }
        }
    } else {
        low = 1
    }
    return CGColor(srgbRed: red * low, green: green * low, blue: blue * low, alpha: 1)
}

enum Theme: String, CaseIterable {
    case auto = "Auto (follows clock)"
    case day = "Day"
    case dusk = "Dusk"
    case night = "Night"

    var resolved: Theme {
        guard self == .auto else { return self }
        switch Calendar.current.component(.hour, from: Date()) {
        case 8..<17: return .day
        case 6..<8, 17..<21: return .dusk
        default: return .night
        }
    }

    // Call on a resolved theme.
    var sky: (top: CGColor, bottom: CGColor) {
        switch self {
        case .day:  return (rgb(0x173A63), rgb(0x3F7498))
        case .dusk: return (rgb(0x1D1238), rgb(0x7A3456))
        default:    return (rgb(0x05060F), rgb(0x141B35))
        }
    }
}

// Every color used by a character. A cell stores an index into this list.
let palette: [CGColor] = [
    rgb(0xFF5C8A), rgb(0xFF9F43), rgb(0xFFE066), rgb(0xC77DFF),  // 0-3 petals
    rgb(0x6EC6FF), rgb(0xFF6B6B), rgb(0xF8F7FF), rgb(0xFF8FD8),  // 4-7 petals
    rgb(0x3FA34D), rgb(0x6BCB5A), rgb(0x9BE564), rgb(0x2D7A46),  // 8-11 greens
    rgb(0xFFFFFF, 0.9), rgb(0xFFFFFF, 0.4),                      // 12-13 stars, clouds
    rgb(0xFFF1A8), rgb(0xD9FF66),                                // 14 sun/moon, 15 firefly
    rgb(0x24574A), rgb(0x2F6B45),                                // 16-17 hills
    rgb(0xFF2E63), rgb(0xB5179E), rgb(0x7209B7), rgb(0x4361EE),  // 18-21 deep shades
    rgb(0x4CC9F0), rgb(0x2EC4B6), rgb(0xFF7B00), rgb(0xFFC300),  // 22-25
    rgb(0xFFC2D9), rgb(0xBDE0FE), rgb(0xE0BBFF)                  // 26-28 pastels
]
let petalColors = Array(0...7)

enum Wallpaper: String, CaseIterable {
    case garden = "Garden"
    case bloom = "Bloom"
    case blackHole = "Black Hole"
    case petalDrift = "Petal Drift"
    case rainstorm = "Rainstorm"
    case japaneseLandscape = "Japanese Landscape"
    case starrySky = "Starry Sky"
    case mercury = "Mercury"
    case venus = "Venus"
    case earth = "Earth"
    case mars = "Mars"
    case jupiter = "Jupiter"
    case saturn = "Saturn"
    case uranus = "Uranus"
    case neptune = "Neptune"
    case christmas = "Christmas"
    case canopy = "The Canopy"

    func makeScene(cols: Int, rows: Int, aspect: Double) -> Canvas {
        switch self {
        case .garden: return Garden(cols: cols, rows: rows)
        case .bloom:  return Bloom(cols: cols, rows: rows, aspect: aspect)
        case .blackHole: return BlackHole(cols: cols, rows: rows, aspect: aspect)
        case .petalDrift: return PetalDrift(cols: cols, rows: rows)
        case .rainstorm: return Rainstorm(cols: cols, rows: rows)
        case .japaneseLandscape: return JapaneseLandscape(cols: cols, rows: rows)
        case .starrySky: return StarrySky(cols: cols, rows: rows)
        case .mercury: return Planet(cols: cols, rows: rows, aspect: aspect, body: .mercury)
        case .venus: return Planet(cols: cols, rows: rows, aspect: aspect, body: .venus)
        case .earth: return Planet(cols: cols, rows: rows, aspect: aspect, body: .earth)
        case .mars: return Planet(cols: cols, rows: rows, aspect: aspect, body: .mars)
        case .jupiter: return Planet(cols: cols, rows: rows, aspect: aspect, body: .jupiter)
        case .saturn: return Saturn(cols: cols, rows: rows, aspect: aspect)
        case .uranus: return Planet(cols: cols, rows: rows, aspect: aspect, body: .uranus)
        case .neptune: return Planet(cols: cols, rows: rows, aspect: aspect, body: .neptune)
        case .christmas: return Christmas(cols: cols, rows: rows)
        case .canopy: return Canopy(cols: cols, rows: rows)
        }
    }

    // Only these scenes use weather, so only they ever cause a lookup.
    var usesWeather: Bool { self == .garden || self == .japaneseLandscape }

    // Scenes with their own sky stay dark even when the app is in light mode.
    var hasSky: Bool { usesWeather || self == .christmas || self == .canopy }

    // A second submenu, for scenes with two settings.
    var extraTitle: String? { self == .christmas ? "Tree Lights" : nil }
    var extraOptions: [String] { self == .christmas ? TreeLights.allCases.map { $0.rawValue } : [] }
    var extraKey: String { "\(rawValue.lowercased())Extra" }
    var savedExtra: String {
        let saved = UserDefaults.standard.string(forKey: extraKey) ?? ""
        return extraOptions.contains(saved) ? saved : (extraOptions.first ?? "")
    }

    // The first entry is the default.
    var options: [String] {
        switch self {
        case .garden: return Theme.allCases.map { $0.rawValue }
        case .bloom: return BloomColor.allCases.map { $0.rawValue }
        case .blackHole: return HoleColor.allCases.map { $0.rawValue }
        case .petalDrift: return PetalColor.allCases.map { $0.rawValue }
        case .rainstorm: return StormColor.allCases.map { $0.rawValue }
        case .japaneseLandscape: return Theme.allCases.map { $0.rawValue }
        case .christmas: return Theme.allCases.map { $0.rawValue }
        case .canopy: return CanopyLight.allCases.map { $0.rawValue }
        case .starrySky: return StarColor.allCases.map { $0.rawValue }
        case .saturn: return SaturnColor.allCases.map { $0.rawValue }
        case .mercury, .venus, .earth, .mars, .jupiter, .uranus, .neptune: return PlanetLook.allCases.map { $0.rawValue }
        }
    }

    var defaultsKey: String {
        switch self {
        case .garden: return "theme"
        case .bloom: return "bloomColor"
        case .blackHole: return "blackHoleColor"
        case .petalDrift: return "petalColor"
        case .rainstorm: return "stormColor"
        case .japaneseLandscape: return "landscapeSky"
        case .christmas: return "christmasSky"
        case .canopy: return "canopyLight"
        case .starrySky: return "starColor"
        case .saturn: return "saturnColor"
        case .mercury, .venus, .earth, .mars, .jupiter, .uranus, .neptune: return "\(rawValue.lowercased())Look"
        }
    }

    var savedOption: String {
        let saved = UserDefaults.standard.string(forKey: defaultsKey) ?? ""
        return options.contains(saved) ? saved : options[0]
    }
}

enum HoleColor: String, CaseIterable {
    case classic = "Classic"
    case gold = "Gold"
    case ice = "Ice"
    case violet = "Violet"
    case emerald = "Emerald"
    case mono = "Monochrome"

    // Seven colors from the coolest part of the disk to the hottest.
    var heat: [Int] {
        switch self {
        case .classic: return [0x7209B7, 0xB5179E, 0xFF2E63, 0xFF7B00, 0xFFC300, 0xFFE066, 0xF8F7FF]
        case .gold:    return [0x7A3E00, 0xA85500, 0xD97700, 0xFF9500, 0xFFB627, 0xFFD870, 0xFFF4D6]
        case .ice:     return [0x1E3A8A, 0x2563EB, 0x4361EE, 0x3FA9F5, 0x4CC9F0, 0xBDE0FE, 0xF8FCFF]
        case .violet:  return [0x4C1D95, 0x6D28D9, 0x8B5CF6, 0xC77DFF, 0xFF8FD8, 0xFFC2D9, 0xFFF5FC]
        case .emerald: return [0x14532D, 0x15803D, 0x22A35A, 0x2EC4B6, 0x6BCB5A, 0xD9FF66, 0xF7FFE8]
        case .mono:    return [0x4A4A4A, 0x666666, 0x858585, 0xA3A3A3, 0xC4C4C4, 0xE2E2E2, 0xFFFFFF]
        }
    }
}

enum PetalColor: String, CaseIterable {
    case mixed = "Mixed"
    case sakura = "Cherry Blossom"
    case autumn = "Autumn"
    case ocean = "Ocean Breeze"
    case lavender = "Lilac"
    case gold = "Golden"
    case snow = "Snow White"

    // Indices into the palette.
    var colors: [Int] {
        switch self {
        case .mixed:    return [0, 7, 26, 6, 3, 28, 5]
        case .sakura:   return [26, 7, 0, 26, 6]
        case .autumn:   return [24, 1, 25, 5, 18]
        case .ocean:    return [4, 22, 27, 21, 23]
        case .lavender: return [3, 28, 19, 6]
        case .gold:     return [25, 2, 24, 1, 14]
        case .snow:     return [6, 27, 12]
        }
    }
}

enum StormColor: String, CaseIterable {
    case electric = "Electric Blue"
    case violet = "Violet"
    case mono = "Monochrome"

    var colors: [Int] {
        switch self {
        case .electric: return [0x173A63, 0x2563EB, 0x6EC6FF, 0xFFFFFF]
        case .violet:   return [0x4C1D95, 0x6D28D9, 0xC77DFF, 0xFFFFFF]
        case .mono:     return [0x555555, 0x999999, 0xD1D5DB, 0xFFFFFF]
        }
    }
}

enum BloomColor: String, CaseIterable {
    case cycle = "Cycle Through All"
    case sunset = "Sunset"
    case twilight = "Twilight"
    case fire = "Fire"
    case rainbow = "Rainbow"
    case sakura = "Sakura"
    case ocean = "Ocean"
    case lavender = "Lavender"
    case gold = "Gold"
    case moonlight = "Moonlight"

    // Indices into the palette. Rings run outer to inner as (tip, base);
    // the two center colors are used for the seeds.
    var scheme: (rings: [(Int, Int)], center: (Int, Int)) {
        switch self {
        case .cycle, .sunset:
            return ([(18, 1), (0, 7), (1, 24), (25, 2)], (25, 2))
        case .twilight:  return ([(21, 4), (20, 3), (19, 7), (0, 2)], (25, 2))
        case .fire:      return ([(5, 24), (1, 25), (25, 2), (2, 6)], (24, 25))
        case .rainbow:   return ([(5, 0), (3, 20), (4, 22), (23, 10)], (25, 2))
        case .sakura:    return ([(26, 7), (7, 0), (26, 0), (6, 26)], (25, 2))
        case .ocean:     return ([(21, 22), (22, 23), (4, 27), (27, 6)], (23, 6))
        case .lavender:  return ([(20, 3), (3, 19), (28, 3), (6, 28)], (2, 6))
        case .gold:      return ([(24, 25), (25, 1), (2, 25), (6, 2)], (24, 1))
        case .moonlight: return ([(4, 27), (27, 6), (6, 27), (6, 12)], (27, 4))
        }
    }
}

// MARK: - Scene objects

struct Flower {
    var x: Int
    var height: Int
    var kind: Int
    var color: Int
    var phase: Double
    var growth: Double   // 0...1, negative means not sprouted yet
    var speed: Double
    var age = 0.0                          // seconds spent in full bloom
    var life = Double.random(in: 25...110) // how long the bloom lasts
}

struct Drifter {
    var x: Double
    var y: Double
    var speed: Double
    var phase: Double
    var color: Int
}

struct Spark {
    var x, y, vx, vy, life: Double
    var color: Int
}

// Flower heads, centred on the middle column of the middle row.
let heads: [[String]] = [
    [" _ ",   "(@)",   " ' "],     // rose
    ["\\|/",  "-O-",   "/|\\"],    // daisy
    [" @ ",   "@o@",   " @ "],     // blossom
    ["   ",   "\\V/",  " Y "],     // tulip
    [" * ",   "*+*",   " * "],     // aster
    [".-.",   "(:)",   "'-'"],     // sunflower
    ["   ",   " & ",   "   "]      // bud
]

// MARK: - Character canvas shared by all wallpapers

class Canvas {
    let cols: Int
    let rows: Int
    var chars: [UInt8]
    var colors: [UInt8]
    // The colors that cells index into. A wallpaper may append its own.
    var inks = palette
    var lightBackground = false
    // Set by the weather: how gray the sky is, and a lightning flash. Both 0...1.
    var gloom = 0.0
    var flash = 0.0

    init(cols: Int, rows: Int) {
        self.cols = max(cols, 20)
        self.rows = max(rows, 15)
        chars = Array(repeating: 32, count: self.cols * self.rows)
        colors = Array(repeating: 0, count: self.cols * self.rows)
    }

    func clear() {
        chars.withUnsafeMutableBufferPointer { buffer in
            buffer.baseAddress?.update(repeating: 32, count: buffer.count)
        }
    }

    func put(_ x: Int, _ y: Int, _ c: Character, _ color: Int) {
        guard x >= 0, x < cols, y >= 0, y < rows, c != " ", let a = c.asciiValue else { return }
        chars[y * cols + x] = a
        colors[y * cols + x] = UInt8(color)
    }

    // All art is ASCII, so bytes can be copied straight into the grid.
    func text(_ x: Int, _ y: Int, _ s: String, _ color: Int) {
        guard y >= 0, y < rows else { return }
        var column = x
        for byte in s.utf8 {
            if byte != 32 && column >= 0 && column < cols {
                chars[y * cols + column] = byte
                colors[y * cols + column] = UInt8(color)
            }
            column += 1
        }
    }

    // Overridden by each wallpaper. `option` is a title from its submenu.
    func apply(option: String, animated: Bool) {}
    func apply(extra: String) {}
    func plant() {}
    func step(_ dt: Double) {}
}

// MARK: - Weather

// What the sky is doing right now. Every value is already scaled to 0...1.
struct Weather: Equatable {
    var rain = 0.0          // falling rain
    var snow = 0.0          // falling snow
    var thunder = false
    var cloud = 0.0         // overcast
    var wind = 0.0          // -1...1, positive blows to the right
    var temperature = 15.0  // degrees Celsius
}

enum WeatherMode: String, CaseIterable {
    case live = "Live (from your location)"
    case off = "Off"
    case rain = "Preview: Rain"
    case thunder = "Preview: Thunderstorm"
    case snow = "Preview: Snow"

    var preview: Weather? {
        switch self {
        case .rain:
            return Weather(rain: 0.7, snow: 0, thunder: false, cloud: 0.9, wind: 0.3, temperature: 8)
        case .thunder:
            return Weather(rain: 0.9, snow: 0, thunder: true, cloud: 1, wind: 0.5, temperature: 14)
        case .snow:
            return Weather(rain: 0, snow: 0.7, thunder: false, cloud: 0.9, wind: 0.15, temperature: -3)
        default:
            return nil
        }
    }
}

// Real weather from Open-Meteo, which needs no account and no API key. The place
// comes from a city the user picked, or from a rough guess based on the IP address.
final class WeatherService {
    static let shared = WeatherService()

    private struct Place {
        let latitude: Double
        let longitude: Double
        let name: String
    }

    private let defaults = UserDefaults.standard
    private let jsonLoader: ((URL, @escaping ([String: Any]?) -> Void) -> Void)?
    private var live = Weather()
    private var timer: Timer?
    private var fetching = false
    private var requestGeneration = 0
    private var active = false
    private var needed = false      // whether the screen is showing a weather wallpaper
    private var lastFetch = Date.distantPast
    private var guessed: Place?
    private var guessedAt = Date.distantPast
    private var snowAmount = 0.0
    private var snowUpdated = CACurrentMediaTime()
    private(set) var summary = "Weather: loading..."

    init(jsonLoader: ((URL, @escaping ([String: Any]?) -> Void) -> Void)? = nil) {
        self.jsonLoader = jsonLoader
    }

    var mode: WeatherMode {
        get { WeatherMode(rawValue: defaults.string(forKey: "weatherMode") ?? "") ?? .off }
        set {
            guard newValue != mode else { return }
            defaults.set(newValue.rawValue, forKey: "weatherMode")
            invalidateFetch(clearCache: false)
            setActive(needed)       // starts or stops the timer for the new mode
        }
    }

    var cityName: String? { defaults.string(forKey: "weatherCityName") }

    var current: Weather {
        switch mode {
        case .off: return Weather()
        case .live: return live
        default: return mode.preview ?? Weather()
        }
    }

    // How deep the snow lies, 0...1. It builds up while it snows and melts after.
    // Several screens can ask in the same frame: each call only adds the time
    // since the previous one.
    var snowLevel: Double {
        let now = CACurrentMediaTime()
        let dt = min(5, max(0, now - snowUpdated))
        snowUpdated = now
        let w = current
        if w.snow > 0.05 {
            snowAmount = min(1, snowAmount + w.snow * dt / 60)
        } else {
            let meltTime = w.rain > 0.05 ? 40.0 : (w.temperature > 2 ? 60.0 : 240.0)
            snowAmount = max(0, snowAmount - dt / meltTime)
        }
        return snowAmount
    }

    // Called whenever the answer to "is the weather being shown?" may have changed.
    // When it is not, stop the timer and ignore responses from in-flight requests.
    func setActive(_ on: Bool) {
        needed = on
        let wanted = on && mode == .live
        guard wanted != active || (wanted && timer == nil) else { return }
        active = wanted
        timer?.invalidate()
        timer = nil
        guard wanted else {
            invalidateFetch(clearCache: false)
            return
        }
        // Open-Meteo refreshes its data every 15 minutes.
        let t = Timer(timeInterval: 900, repeats: true) { [weak self] _ in self?.refresh() }
        t.tolerance = 60
        RunLoop.main.add(t, forMode: .common)
        timer = t
        refresh()
    }

    // Skips the request if the data is still fresh, e.g. after un-pausing.
    func refresh(force: Bool = false) {
        guard active, mode == .live, !fetching else { return }
        guard force || Date().timeIntervalSince(lastFetch) > 840 else { return }
        fetching = true
        let generation = requestGeneration
        place(generation: generation) { [weak self] place in
            guard let self = self, generation == self.requestGeneration else { return }
            guard let place = place else {
                self.fetching = false
                self.summary = "Weather: location unavailable"
                return
            }
            self.fetchWeather(place, generation: generation)
        }
    }

    private func invalidateFetch(clearCache: Bool = true) {
        requestGeneration += 1
        fetching = false
        if clearCache { lastFetch = .distantPast }
    }

    // Looks a city up by name and keeps it. Calls back with whether it was found.
    func setCity(_ query: String, done: @escaping (Bool) -> Void) {
        invalidateFetch()
        let generation = requestGeneration
        var components = URLComponents(string: "https://geocoding-api.open-meteo.com/v1/search")!
        components.queryItems = [URLQueryItem(name: "name", value: query),
                                 URLQueryItem(name: "count", value: "1"),
                                 URLQueryItem(name: "language", value: "en"),
                                 URLQueryItem(name: "format", value: "json")]
        getJSON(components.url!.absoluteString) { json in
            guard generation == self.requestGeneration else { return }
            guard let hit = (json?["results"] as? [[String: Any]])?.first,
                  let lat = (hit["latitude"] as? NSNumber)?.doubleValue,
                  let lon = (hit["longitude"] as? NSNumber)?.doubleValue else {
                done(false)
                return
            }
            let name = [hit["name"] as? String, hit["country"] as? String].compactMap { $0 }.joined(separator: ", ")
            self.defaults.set(lat, forKey: "weatherCityLat")
            self.defaults.set(lon, forKey: "weatherCityLon")
            self.defaults.set(name, forKey: "weatherCityName")
            if self.mode != .live { self.mode = .live }
            else { self.refresh(force: true) }
            done(true)
        }
    }

    func useMyLocation() {
        invalidateFetch()
        for key in ["weatherCityLat", "weatherCityLon", "weatherCityName"] {
            defaults.removeObject(forKey: key)
        }
        if mode != .live { mode = .live }
        else { refresh(force: true) }
    }

    // MARK: lookups

    private func place(generation: Int, _ done: @escaping (Place?) -> Void) {
        if let name = cityName,
           defaults.object(forKey: "weatherCityLat") != nil {
            done(Place(latitude: defaults.double(forKey: "weatherCityLat"),
                       longitude: defaults.double(forKey: "weatherCityLon"), name: name))
            return
        }
        // The IP address is only looked up every few hours.
        if let known = guessed, Date().timeIntervalSince(guessedAt) < 6 * 3600 {
            done(known)
            return
        }
        getJSON("https://ipwho.is/") { json in
            guard generation == self.requestGeneration else { return }
            if let json = json, json["success"] as? Bool != false, let p = self.parsePlace(json) {
                self.remember(p, done)
                return
            }
            self.getJSON("https://ipapi.co/json/") { json in
                guard generation == self.requestGeneration else { return }
                if let json = json, let p = self.parsePlace(json) {
                    self.remember(p, done)
                } else {
                    done(self.guessed)
                }
            }
        }
    }

    private func remember(_ p: Place, _ done: (Place?) -> Void) {
        guessed = p
        guessedAt = Date()
        done(p)
    }

    private func parsePlace(_ json: [String: Any]) -> Place? {
        guard let lat = (json["latitude"] as? NSNumber)?.doubleValue,
              let lon = (json["longitude"] as? NSNumber)?.doubleValue else { return nil }
        // Rounded to about a kilometer: plenty for weather.
        return Place(latitude: (lat * 100).rounded() / 100, longitude: (lon * 100).rounded() / 100,
                     name: json["city"] as? String ?? "your area")
    }

    private func fetchWeather(_ place: Place, generation: Int) {
        let url = "https://api.open-meteo.com/v1/forecast?latitude=\(place.latitude)&longitude=\(place.longitude)"
            + "&current=temperature_2m,weather_code,cloud_cover,wind_speed_10m,wind_direction_10m&timezone=auto"
        getJSON(url) { json in
            guard generation == self.requestGeneration else { return }
            self.fetching = false
            guard let c = json?["current"] as? [String: Any],
                  let temperature = (c["temperature_2m"] as? NSNumber)?.doubleValue,
                  let code = (c["weather_code"] as? NSNumber)?.intValue else {
                self.summary = "Weather: could not load"
                return
            }
            self.lastFetch = Date()
            let cover = ((c["cloud_cover"] as? NSNumber)?.doubleValue ?? 0) / 100
            let speed = (c["wind_speed_10m"] as? NSNumber)?.doubleValue ?? 0
            let from = (c["wind_direction_10m"] as? NSNumber)?.doubleValue ?? 0
            self.live = WeatherService.weather(code: code, temperature: temperature, cover: cover,
                                               speed: speed, direction: from)
            self.summary = "\(WeatherService.describe(self.live)), \(Int(temperature.rounded())) °C in \(place.name)"
        }
    }

    private func getJSON(_ address: String, _ done: @escaping ([String: Any]?) -> Void) {
        guard let url = URL(string: address) else {
            NSLog("Ascii World weather: invalid request URL")
            done(nil)
            return
        }
        if let jsonLoader = jsonLoader {
            jsonLoader(url, done)
            return
        }
        var request = URLRequest(url: url, timeoutInterval: 15)
        request.setValue("AsciiWorld", forHTTPHeaderField: "User-Agent")
        URLSession.shared.dataTask(with: request) { data, response, error in
            guard error == nil, let response = response as? HTTPURLResponse,
                  (200..<300).contains(response.statusCode), let data = data else {
                NSLog("Ascii World weather: request failed: %@", error?.localizedDescription ?? "invalid HTTP response")
                DispatchQueue.main.async { done(nil) }
                return
            }
            do {
                let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]
                if json == nil { NSLog("Ascii World weather: invalid response format") }
                DispatchQueue.main.async { done(json) }
            } catch {
                NSLog("Ascii World weather: invalid JSON: %@", error.localizedDescription)
                DispatchQueue.main.async { done(nil) }
            }
        }.resume()
    }

    // Turns a WMO weather code into what the wallpaper shows. Rain that falls
    // below 0 °C is snow.
    static func weather(code: Int, temperature: Double, cover: Double,
                        speed: Double, direction: Double) -> Weather {
        var rain = 0.0, snow = 0.0
        switch code {
        case 51: rain = 0.2
        case 53: rain = 0.3
        case 55: rain = 0.4
        case 56: rain = 0.3
        case 57: rain = 0.4
        case 61: rain = 0.45
        case 63: rain = 0.7
        case 65: rain = 1.0
        case 66: rain = 0.5
        case 67: rain = 0.9
        case 80: rain = 0.5
        case 81: rain = 0.8
        case 82: rain = 1.0
        case 95: rain = 0.8
        case 96, 99: rain = 1.0
        case 71: snow = 0.4
        case 73: snow = 0.7
        case 75: snow = 1.0
        case 77: snow = 0.3
        case 85: snow = 0.5
        case 86: snow = 1.0
        default: break
        }
        if rain > 0 && temperature < 0 {
            snow = rain
            rain = 0
        }
        var w = Weather()
        w.rain = rain
        w.snow = snow
        w.thunder = [95, 96, 99].contains(code)
        w.temperature = temperature
        // Thin or broken cloud is left out; only a mostly gray sky is drawn.
        w.cloud = min(1, max(0, (cover - 0.35) / 0.65))
        if code == 45 || code == 48 { w.cloud = max(w.cloud, 0.7) }
        if rain > 0 || snow > 0 { w.cloud = max(w.cloud, 0.8) }
        if w.thunder { w.cloud = 1 }
        // The direction is where the wind comes from, so a west wind blows right.
        w.wind = -sin(direction * Double.pi / 180) * min(1, max(0, speed / 35))
        return w
    }

    static func describe(_ w: Weather) -> String {
        if w.thunder { return "Thunderstorm" }
        if w.snow > 0 { return "Snow" }
        if w.rain > 0 { return w.rain < 0.35 ? "Light rain" : "Rain" }
        return w.cloud > 0.5 ? "Cloudy" : "Clear"
    }
}

// A hash that gives the same number for the same cell every frame.
private func cellNoise(_ x: Int, _ y: Int, _ salt: Int = 0) -> Int {
    var n = x &* 374761393 &+ y &* 668265263 &+ salt &* 1442695041
    n = (n ^ (n >> 13)) &* 1274126177
    return (n ^ (n >> 16)) & 0x7fffffff
}

// The weather effects for one scene: rain, snow, lightning, gray cloud and a
// layer of settled snow. Each scene owns one, calls `update` at the start of
// a frame and `drawPrecipitation` at the end.
final class WeatherFX {
    private struct Drop { var x: Double; var y: Double; let speed: Double; let length: Int }
    private struct Flake { var x: Double; var y: Double; let speed: Double; let phase: Double }
    private struct BoltCell { let x: Int; let y: Int; let stage: Int; let char: Character }

    private unowned let canvas: Canvas
    private let rainInk: Int, rainDarkInk: Int, snowInk: Int, iceInk: Int
    private let boltInk: Int, cloudInk: Int, cloudDarkInk: Int

    // Eased toward the real weather so changes fade in and out.
    private(set) var cover = 0.0      // how gray the sky is
    private(set) var gale = 0.0       // extra sideways wind for the scene
    private(set) var snowLevel = 0.0  // how much snow has settled
    private var rain = 0.0
    private var snow = 0.0
    private var storm = 0.0
    private var time = 0.0

    private var drops: [Drop] = []
    private var flakes: [Flake] = []
    private var splashes: [(x: Int, life: Double)] = []
    private var bolt: [BoltCell] = []
    private var boltMaxStage = 0
    private var boltAge: Double?
    private var rumbled = false
    private var rumble = 0.0
    private var strikeIn = Double.random(in: 2...5)

    init(_ canvas: Canvas) {
        self.canvas = canvas
        let base = canvas.inks.count
        canvas.inks += [rgb(0x9CC3E6), rgb(0x6F93BD), rgb(0xFFFFFF), rgb(0xBFE0FF),
                        rgb(0xFFF7C2), rgb(0x8C95AB), rgb(0x5E667D)]
        rainInk = base
        rainDarkInk = base + 1
        snowInk = base + 2
        iceInk = base + 3
        boltInk = base + 4
        cloudInk = base + 5
        cloudDarkInk = base + 6
        let area = canvas.cols * canvas.rows
        drops = (0..<max(30, area / 16)).map { _ in
            Drop(x: .random(in: 0..<Double(canvas.cols)), y: .random(in: -6..<Double(canvas.rows)),
                 speed: .random(in: 14...22), length: .random(in: 2...5))
        }
        flakes = (0..<max(30, area / 22)).map { _ in
            Flake(x: .random(in: 0..<Double(canvas.cols)), y: .random(in: 0..<Double(canvas.rows)),
                  speed: .random(in: 2...4.5), phase: .random(in: 0...6.28))
        }
    }

    // MARK: per frame

    func update(_ dt: Double) {
        time += dt
        let w = WeatherService.shared.current
        let k = min(1, dt * 0.5)
        rain += (w.rain - rain) * k
        snow += (w.snow - snow) * k
        cover += (max(w.cloud, w.rain, w.snow, w.thunder ? 1 : 0) - cover) * k
        storm += ((w.thunder ? 1 : 0) - storm) * k
        gale += (w.wind * 1.4 - gale) * k
        snowLevel = WeatherService.shared.snowLevel
        canvas.gloom = min(1, max(cover * 0.45, rain * 0.7, snow * 0.5, storm * 0.9))

        if storm > 0.5 {
            strikeIn -= dt
            if strikeIn <= 0 {
                makeBolt()
                boltAge = 0
                rumbled = false
                strikeIn = .random(in: 3...9)
            }
        }
        if let age = boltAge {
            let now = age + dt
            canvas.flash = flashAmount(now)
            // The rumble arrives a moment after the light.
            if now > 0.8 && !rumbled {
                rumbled = true
                rumble = 0.9
            }
            boltAge = now < 1.2 ? now : nil
        } else {
            canvas.flash = 0
        }
        rumble = max(0, rumble - dt)
    }

    // Gray cloud along the top that sits behind the scenery.
    func drawOvercast(_ c: Canvas) {
        guard cover > 0.25 else { return }
        let deepest = max(2, min(7, c.rows / 5))
        for x in 0..<c.cols {
            let d = Double(x)
            let wobble = 0.55 + 0.25 * sin(d * 0.09 + time * 0.07) + 0.2 * sin(d * 0.23 - time * 0.11)
            let depth = Int((Double(deepest) * cover * wobble).rounded())
            guard depth >= 1 else { continue }
            for y in 1...depth {
                let i = y * c.cols + x
                guard c.chars[i] == 32 else { continue }
                let n = cellNoise(x, y)
                c.chars[i] = y == depth ? UInt8(ascii: "~") : (n % 4 == 0 ? UInt8(ascii: "(") : (n % 4 == 1 ? UInt8(ascii: ")") : UInt8(ascii: ":")))
                c.colors[i] = UInt8((n / 4) % 2 == 0 ? cloudInk : cloudDarkInk)
            }
        }
    }

    // Snow settles on the top of everything the scene has drawn so far, and
    // clings to the surfaces themselves. `accepts` says which colors count as
    // scenery, so clouds, stars and creatures stay clean.
    func settleSnow(_ c: Canvas, accepts: [Bool]) {
        let level = snowLevel
        guard level > 0.03 else { return }
        for y in 2..<c.rows {
            for x in 0..<c.cols {
                let i = y * c.cols + x
                guard c.chars[i] != 32, accepts[Int(c.colors[i])] else { continue }
                let n = Double(cellNoise(x, y, 5) % 1000) / 1000
                if c.chars[i - c.cols] == 32 && n < level {
                    c.chars[i - c.cols] = UInt8(ascii: level > 0.6 && n < level * 0.6 ? "~" : ".")
                    c.colors[i - c.cols] = UInt8(n < level * 0.5 ? snowInk : iceInk)
                }
                if Double(cellNoise(x, y, 9) % 1000) / 1000 < level * 0.5 {
                    c.colors[i] = UInt8(cellNoise(x, y, 3) % 3 == 0 ? iceInk : snowInk)
                }
            }
        }
    }

    // Rain, snow and lightning go on top. `skip` marks cells to leave alone.
    func drawPrecipitation(_ c: Canvas, skip: [Bool]?, dt: Double) {
        let cols = Double(c.cols), rows = Double(c.rows)
        let drift = 4 + gale * 9

        if rain > 0.02 {
            for i in 0..<Int(Double(drops.count) * rain) {
                drops[i].x += drift * dt
                drops[i].y += drops[i].speed * dt
                if drops[i].x >= cols { drops[i].x -= cols }
                if drops[i].x < 0 { drops[i].x += cols }
                if drops[i].y > rows + Double(drops[i].length) {
                    drops[i].y = -Double(drops[i].length)
                    drops[i].x = .random(in: 0..<cols)
                    if splashes.count < 40 && Bool.random() {
                        splashes.append((x: Int.random(in: 0..<c.cols), life: 0.25))
                    }
                }
                let d = drops[i]
                let lean = drift / d.speed
                for tail in 0..<d.length {
                    let x = Int(d.x - lean * Double(tail)), y = Int(d.y - Double(tail))
                    guard x >= 0, x < c.cols, y >= 1, y < c.rows, skip?[y * c.cols + x] != true else { continue }
                    let slash: Character = lean > 0.25 ? "\\" : (lean < -0.25 ? "/" : "|")
                    c.put(x, y, tail == 0 ? "'" : (tail == d.length - 1 ? "." : slash),
                          tail == 0 ? rainInk : rainDarkInk)
                }
            }
        }
        for i in splashes.indices { splashes[i].life -= dt }
        splashes.removeAll { $0.life <= 0 }
        for s in splashes where skip?[(c.rows - 2) * c.cols + s.x] != true {
            c.put(s.x, c.rows - 2, "o", rainInk)
        }

        if snow > 0.02 {
            for i in 0..<Int(Double(flakes.count) * snow) {
                flakes[i].y += flakes[i].speed * dt
                flakes[i].x += (gale * 4 + sin(time * 0.9 + flakes[i].phase) * 1.5) * dt
                if flakes[i].x >= cols { flakes[i].x -= cols }
                if flakes[i].x < 0 { flakes[i].x += cols }
                if flakes[i].y >= rows - 1 {
                    flakes[i].y = 0
                    flakes[i].x = .random(in: 0..<cols)
                }
                let f = flakes[i]
                let x = Int(f.x), y = Int(f.y)
                guard y >= 1, skip?[y * c.cols + x] != true else { continue }
                let shape: Character = f.speed > 3.6 ? "*" : (sin(time * 2 + f.phase) > 0.4 ? "+" : ".")
                c.put(x, y, shape, f.phase > 3.2 ? snowInk : iceInk)
            }
        }

        if let age = boltAge, age < 0.6 {
            let shown = Int(Double(boltMaxStage) * min(1, age / 0.12))
            for cell in bolt where cell.stage <= shown && cell.y < c.rows &&
                skip?[cell.y * c.cols + cell.x] != true {
                c.put(cell.x, cell.y, cell.char, boltInk)
            }
        }

        // The rumble shakes the whole picture sideways for a moment.
        if rumble > 0 && Int(time * 20) % 2 == 0 {
            let shift = rumble > 0.4 ? 1 : -1
            for y in 0..<c.rows {
                let row = y * c.cols
                if shift > 0 {
                    for x in stride(from: c.cols - 1, to: 0, by: -1) {
                        c.chars[row + x] = c.chars[row + x - 1]
                        c.colors[row + x] = c.colors[row + x - 1]
                    }
                    c.chars[row] = 32
                } else {
                    for x in 0..<(c.cols - 1) {
                        c.chars[row + x] = c.chars[row + x + 1]
                        c.colors[row + x] = c.colors[row + x + 1]
                    }
                    c.chars[row + c.cols - 1] = 32
                }
            }
        }
    }

    // Two quick flickers, then a fade.
    private func flashAmount(_ age: Double) -> Double {
        switch age {
        case ..<0.07: return 1
        case ..<0.13: return 0.2
        case ..<0.22: return 0.85
        default: return 0.85 * exp(-(age - 0.22) * 7)
        }
    }

    private func makeBolt() {
        bolt.removeAll(keepingCapacity: true)
        let cols = canvas.cols, rows = canvas.rows
        var x = Int.random(in: (cols / 4)..<max(cols / 4 + 1, cols * 3 / 4))
        let shortest = max(6, rows * 2 / 3)
        let length = min(rows - 3, Int.random(in: shortest...max(shortest, rows - 4)))
        for offset in 0..<length {
            let before = x
            x = min(cols - 1, max(0, x + Int.random(in: -2...2)))
            bolt.append(BoltCell(x: x, y: 1 + offset, stage: offset,
                                 char: x > before ? "\\" : (x < before ? "/" : "|")))
        }
        for (n, index) in [length / 3, length * 2 / 3].enumerated() where index < bolt.count {
            let root = bolt[index]
            let dir = n == 0 ? 1 : -1
            for offset in 1...Int.random(in: 4...8) {
                let fx = root.x + dir * offset
                guard fx >= 0, fx < cols else { break }
                bolt.append(BoltCell(x: fx, y: root.y + offset / 2, stage: index + offset,
                                     char: offset % 2 == 0 ? "|" : (dir > 0 ? "\\" : "/")))
            }
        }
        boltMaxStage = bolt.map(\.stage).max() ?? 0
    }
}

// MARK: - Garden

final class Garden: Canvas {
    private var time = 0.0
    private var flowers: [Flower] = []
    private var stars: [Drifter] = []
    private var clouds: [Drifter] = []
    private var petals: [Drifter] = []
    private var butterflies: [Drifter] = []
    private var fireflies: [Drifter] = []
    private var bees: [Drifter] = []
    private var birds: [Drifter] = []
    private var shed: [Spark] = []          // petals dropped by fading flowers
    private var blooms: [(x: Int, y: Int)] = []
    private var rabbitX = -8.0
    private var rabbitWait = 3.0
    private var meteor: Spark?
    private var theme = Theme.auto
    private(set) var mode = Theme.night    // the sky being shown now
    private var fx: WeatherFX!
    // Colors of the scenery that snow can settle on: greens, hills and flower heads.
    private static let snowy: [Bool] = (0..<256).map { ($0 <= 11 && $0 != 6) || $0 == 16 || $0 == 17 }

    override func apply(option: String, animated: Bool) {
        theme = Theme(rawValue: option) ?? .auto
    }

    override init(cols: Int, rows: Int) {
        super.init(cols: cols, rows: rows)
        fx = WeatherFX(self)
        plant()
    }

    override func plant() {
        let w = Double(cols), h = Double(rows)
        let tallest = max(6, rows * 2 / 5)

        flowers = (0..<max(6, cols / 5)).map { _ in
            Flower(x: Int.random(in: 1..<(cols - 1)),
                   height: Int.random(in: 4...tallest),
                   kind: Int.random(in: 0..<heads.count),
                   color: petalColors.randomElement()!,
                   phase: .random(in: 0...6.28),
                   growth: .random(in: -0.8...0.4),
                   speed: .random(in: 0.04...0.12))
        }.sorted { $0.height > $1.height }   // short flowers drawn in front

        func scatter(_ n: Int, _ ys: ClosedRange<Double>, _ speeds: ClosedRange<Double>) -> [Drifter] {
            (0..<n).map { _ in
                Drifter(x: .random(in: 0..<w), y: .random(in: ys),
                        speed: .random(in: speeds), phase: .random(in: 0...6.28),
                        color: petalColors.randomElement()!)
            }
        }
        stars = scatter(cols * rows / 90, 0...(h * 0.6), 0.5...2)
        clouds = scatter(max(3, cols / 45), 2...(h * 0.3), 0.4...1.2)
        petals = scatter(cols / 8, 0...h, 0.8...2.2)
        butterflies = scatter(max(3, cols / 40), (h * 0.4)...(h * 0.8), 2...5)
        fireflies = scatter(cols / 6, (h * 0.45)...(h - 3), 0.3...1)
        bees = scatter(max(4, cols / 25), 0...1, 1.5...3)
        // One loose flock, flying close together.
        birds = scatter(7, (h * 0.12)...(h * 0.28), 5...6)
        for i in birds.indices { birds[i].x = Double(i * 5) + .random(in: 0...3) }
        shed = []
        meteor = nil
        rabbitX = -8
        rabbitWait = 3
    }

    private func wind(_ x: Double) -> Double {
        let breeze = sin(time * 1.1 + x * 0.07) * 0.7 + sin(time * 0.43 + x * 0.023) * 0.5
        // Every 14 seconds a gust sweeps from left to right.
        let front = time.truncatingRemainder(dividingBy: 14) * Double(cols) / 5 - 20
        let distance = (x - front) / 14
        return breeze + 1.4 * exp(-distance * distance) + fx.gale
    }

    override func step(_ dt: Double) {
        time += dt
        clear()
        mode = theme.resolved
        fx.update(dt)
        drawSky(dt, mode)
        fx.drawOvercast(self)
        drawMeteor(dt, mode)
        drawBirds(dt, mode)
        drawHills()
        drawFlowers(dt)
        drawGrass()
        fx.settleSnow(self, accepts: Garden.snowy)
        drawRabbit(dt)
        drawCreatures(dt, mode)
        drawBees(dt, mode)
        drawShed(dt)
        fx.drawPrecipitation(self, skip: nil, dt: dt)
    }

    private func drawSky(_ dt: Double, _ mode: Theme) {
        let skyOpen = fx.cover < 0.5      // sun, moon and stars hide behind weather
        if mode != .day && skyOpen {
            for s in stars {
                let glow = sin(time * s.speed + s.phase)
                if glow > -0.6 {
                    put(Int(s.x), Int(s.y), glow > 0.85 ? "*" : (glow > 0.3 ? "+" : "."),
                        glow > 0.3 ? 12 : 13)
                }
            }
        }

        let orb = mode == .night
            ? ["  _..  ", " /  /  ", "|  |   ", " \\  \\_ ", "  '--' "]
            : [" \\ | / ", "  .-.  ", "-(   )-", "  '-'  ", " / | \\ "]
        if skyOpen {
            for (i, line) in orb.enumerated() { text(cols * 4 / 5, 3 + i, line, 14) }
        }

        let cloud = ["    .--.     ", " .-(    ).-. ", "(___.__)____)"]
        for i in clouds.indices {
            clouds[i].x += clouds[i].speed * dt
            if clouds[i].x > Double(cols) { clouds[i].x = -14 }
            for (j, line) in cloud.enumerated() {
                text(Int(floor(clouds[i].x)), Int(clouds[i].y) + j, line, 13)
            }
        }
    }

    private func drawHills() {
        for x in 0..<cols {
            let d = Double(x)
            let far = Int(Double(rows) * 0.68 + sin(d * 0.035) * 3 + sin(d * 0.011 + 2) * 2)
            let near = Int(Double(rows) * 0.80 + sin(d * 0.05 + 4) * 2)
            put(x, far, "~", 16)
            for y in stride(from: far + 2, to: rows, by: 2) where (x + y) % 5 == 0 {
                put(x, y, ".", 16)
            }
            put(x, near, "^", 17)
        }
    }

    private func drawFlowers(_ dt: Double) {
        let ground = rows - 2
        blooms.removeAll(keepingCapacity: true)
        for i in flowers.indices {
            flowers[i].growth = min(1, flowers[i].growth + flowers[i].speed * dt)
            if flowers[i].growth >= 1 { flowers[i].age += dt }
            if flowers[i].age > flowers[i].life { wilt(i) }
            let f = flowers[i]
            if f.growth <= 0 { continue }

            let length = max(1, Int(Double(f.height) * f.growth))
            let bend = wind(Double(f.x) + f.phase)
            var tipX = f.x
            var previous = f.x

            for s in 0..<length {
                let ratio = Double(s) / Double(f.height)
                tipX = f.x + Int((bend * ratio * ratio * 2.5).rounded())
                let stem: Character = tipX > previous ? "/" : (tipX < previous ? "\\" : "|")
                put(tipX, ground - s, stem, 8)
                if s > 0 && s % 3 == 0 && s < length - 2 {
                    let left = (s / 3 + f.x) % 2 == 0
                    text(left ? tipX - 2 : tipX + 1, ground - s, left ? "\\_" : "_/", 9)
                }
                previous = tipX
            }

            let tipY = ground - length
            if f.growth < 0.6 {
                put(tipX, tipY, "o", 10)
            } else if f.growth < 0.85 {
                put(tipX, tipY, "&", f.color)
            } else {
                blooms.append((x: tipX, y: tipY))
                for (dy, line) in heads[f.kind].enumerated() {
                    for (dx, c) in line.enumerated() {
                        let centre = dx == 1 && dy == 1
                        put(tipX + dx - 1, tipY + dy - 1, c, centre && f.kind != 6 ? 2 : f.color)
                    }
                }
            }
        }
    }

    // The bloom scatters its petals, then a new seed sprouts in the same spot.
    private func wilt(_ i: Int) {
        let f = flowers[i]
        let tipY = Double(rows - 2 - f.height)
        for _ in 0..<9 {
            shed.append(Spark(x: Double(f.x) + .random(in: -1...1), y: tipY,
                              vx: .random(in: -3...5), vy: .random(in: -2...1),
                              life: .random(in: 3...6), color: f.color))
        }
        flowers[i].growth = .random(in: -0.6 ... -0.1)
        flowers[i].age = 0
        flowers[i].life = .random(in: 25...110)
        flowers[i].color = petalColors.randomElement()!
        flowers[i].kind = Int.random(in: 0..<heads.count)
    }

    private func drawShed(_ dt: Double) {
        for i in shed.indices {
            shed[i].life -= dt
            shed[i].vy = min(2.5, shed[i].vy + 1.5 * dt)
            shed[i].x += (shed[i].vx + wind(shed[i].x) * 2) * dt
            shed[i].y = min(Double(rows - 2), shed[i].y + shed[i].vy * dt)
            let p = shed[i]
            put(Int(p.x), Int(p.y), sin(time * 5 + p.x) > 0 ? "*" : ",", p.color)
        }
        shed.removeAll { $0.life <= 0 }
    }

    private func drawBees(_ dt: Double, _ mode: Theme) {
        guard mode != .night, fx.cover < 0.4, !blooms.isEmpty else { return }
        for i in bees.indices {
            // Each bee circles one bloom, then moves on to another.
            let visit = Int((time + bees[i].phase * 3) / 9)
            let target = blooms[(i * 7 + visit * 13) % blooms.count]
            let a = time * bees[i].speed + bees[i].phase
            let goalX = Double(target.x) + cos(a) * 3
            let goalY = Double(target.y) + sin(a * 2) * 1.5 - 1
            let pull = min(1, dt * 1.8)
            bees[i].x += (goalX - bees[i].x) * pull
            bees[i].y += (goalY - bees[i].y) * pull
            let x = Int(bees[i].x.rounded()), y = Int(bees[i].y.rounded())
            put(x, y, "8", 25)
            put(x, y - 1, sin(time * 20 + a) > 0 ? "\"" : "'", 6)
        }
    }

    private func drawBirds(_ dt: Double, _ mode: Theme) {
        guard mode != .night, fx.cover < 0.5 else { return }
        for i in birds.indices {
            birds[i].x += birds[i].speed * dt
            if birds[i].x > Double(cols) + 30 { birds[i].x -= Double(cols) + 60 }
            let b = birds[i]
            let y = b.y + sin(time * 0.8 + b.phase) * 1.5
            text(Int(floor(b.x)), Int(y), sin(time * 5 + b.phase) > 0 ? "\\v/" : "_v_", 6)
        }
    }

    private func drawRabbit(_ dt: Double) {
        if rabbitWait > 0 { rabbitWait -= dt; return }
        // Hops for most of each beat, then pauses on the ground.
        let beat = time.truncatingRemainder(dividingBy: 1)
        let hopping = beat < 0.65
        if hopping { rabbitX += 9 * dt }
        let lift = hopping ? Int((sin(beat / 0.65 * Double.pi) * 3).rounded()) : 0
        let art = [" (\\(\\", " ( -.-)", "o(_(\")(\")"]
        let x = Int(floor(rabbitX)), top = rows - 4 - lift
        for (j, line) in art.enumerated() {
            // Blank out the cells inside the outline so flowers do not show through.
            let body = Array(line)
            if let first = body.firstIndex(where: { $0 != " " }) {
                for k in first..<body.count {
                    let cx = x + k, cy = top + j
                    if cx >= 0, cx < cols, cy >= 0, cy < rows { chars[cy * cols + cx] = 32 }
                }
            }
            text(x, top + j, line, 6)
        }
        if rabbitX > Double(cols) + 4 {
            rabbitX = -12
            rabbitWait = .random(in: 8...25)
        }
    }

    private func drawMeteor(_ dt: Double, _ mode: Theme) {
        guard mode != .day, fx.cover < 0.5 else { return }
        if var m = meteor {
            m.x += m.vx * dt
            m.y += m.vy * dt
            m.life -= dt
            for k in 0..<8 {
                let back = Double(k) * 0.025
                put(Int(m.x - m.vx * back), Int(m.y - m.vy * back),
                    k == 0 ? "@" : (k < 3 ? "*" : "."), k < 3 ? 12 : 13)
            }
            meteor = m.life > 0 ? m : nil
        } else if Double.random(in: 0..<1) < dt / 7 {
            meteor = Spark(x: .random(in: 0..<Double(cols) * 0.7),
                           y: .random(in: 1...Double(rows) * 0.25),
                           vx: .random(in: 35...60), vy: .random(in: 8...18),
                           life: 1.2, color: 12)
        }
    }

    private func drawGrass() {
        for x in 0..<cols {
            let w = wind(Double(x))
            let blade: Character = w > 0.35 ? "/" : (w < -0.35 ? "\\" : "|")
            let seed = (x * 7919) % 11
            put(x, rows - 1, seed % 3 == 0 ? "W" : "w", seed % 2 == 0 ? 11 : 8)
            if seed > 3 { put(x, rows - 2, blade, seed % 2 == 0 ? 9 : 10) }
            if seed > 8 { put(x, rows - 3, blade, 10) }
        }
    }

    private func drawCreatures(_ dt: Double, _ mode: Theme) {
        let w = Double(cols), h = Double(rows)

        for i in petals.indices {
            petals[i].y += petals[i].speed * dt
            petals[i].x += (wind(petals[i].x) * 2 + 1.5) * dt
            if petals[i].y >= h - 2 { petals[i].y = 0; petals[i].x = .random(in: 0..<w) }
            if petals[i].x >= w { petals[i].x -= w }
            if petals[i].x < 0 { petals[i].x += w }
            let shape: Character = sin(time * 3 + petals[i].phase) > 0 ? "," : "'"
            put(Int(petals[i].x), Int(petals[i].y), shape, petals[i].color)
        }

        if fx.cover >= 0.5 {
            // Fireflies and butterflies stay out of the rain.
        } else if mode == .night {
            for i in fireflies.indices {
                let p = fireflies[i].phase
                fireflies[i].x += sin(time * 0.7 + p) * fireflies[i].speed * dt * 3
                let y = fireflies[i].y + sin(time * 0.9 + p * 2) * 2
                if sin(time * 2 + p * 3) > 0 {
                    put(Int(fireflies[i].x), Int(y), "*", 15)
                }
            }
        } else {
            for i in butterflies.indices {
                butterflies[i].x += butterflies[i].speed * dt
                if butterflies[i].x > w + 3 { butterflies[i].x = -3 }
                let b = butterflies[i]
                let y = b.y + sin(time * 1.5 + b.phase) * 3
                let wings = sin(time * 9 + b.phase) > 0 ? "}i{" : ")i("
                text(Int(floor(b.x)), Int(y), wings, b.color)
            }
        }
    }
}

// MARK: - Bloom: one large flower opening on black

final class Bloom: Canvas {
    private struct Layer {
        let petals: Int
        let size: Double    // fraction of the full flower radius
        let delay: Double   // seconds before this ring starts to open
        let spin: Double    // radians per second
    }

    private let layers = [
        Layer(petals: 8,  size: 1.00, delay: 0.0, spin: 0.025),
        Layer(petals: 7,  size: 0.78, delay: 1.2, spin: -0.035),
        Layer(petals: 6,  size: 0.58, delay: 2.4, spin: 0.05),
        Layer(petals: 5,  size: 0.39, delay: 3.6, spin: -0.07)
    ]

    private var colorChoice = BloomColor.cycle
    private var snapNext = false

    override func apply(option: String, animated: Bool) {
        colorChoice = BloomColor(rawValue: option) ?? .cycle
        if !animated { snapNext = true }
    }
    private var cycleIndex = 0
    private func color(at index: Int) -> BloomColor {
        if colorChoice != .cycle { return colorChoice }
        let all = BloomColor.allCases.filter { $0 != .cycle }
        return all[index % all.count]
    }

    // Ten blendable colors: tip and base for four rings, then two for the center.
    // They live after the shared palette in `inks`.
    private let firstInk = palette.count
    private var shown: [[CGFloat]] = []
    private var fadeFrom: [[CGFloat]] = []
    private var fadeTo: [[CGFloat]] = []
    private var fadeProgress = 1.0
    private var fadeLength = 1.0
    private var lastChoice = BloomColor.cycle
    private var clock = 0.0      // never resets, so rotation has no jumps
    private let lead = 4.0       // the color fade starts this long before the speck

    private func updateColors(_ dt: Double) {
        // Start turning toward the next colors while the flower is still closing.
        let upcoming = time > cycle - lead ? cycleIndex + 1 : cycleIndex
        let s = color(at: upcoming).scheme
        let indices = s.rings.flatMap { [$0.0, $0.1] } + [s.center.0, s.center.1]
        let target = indices.map { palette[$0].components ?? [1, 1, 1, 1] }

        if clock == 0 || snapNext {   // first frame, or paused: no fade
            snapNext = false
            shown = target
            fadeTo = target
            fadeProgress = 1
        } else if target != fadeTo {
            fadeFrom = shown
            fadeTo = target
            fadeProgress = 0
            // Quick when picked from the menu, slow when cycling.
            fadeLength = colorChoice != lastChoice ? 1.5 : 8
        }
        lastChoice = colorChoice

        if fadeProgress < 1 {
            fadeProgress = min(1, fadeProgress + dt / fadeLength)
            let k = CGFloat(ease(fadeProgress))
            shown = zip(fadeFrom, fadeTo).map { pair in
                zip(pair.0, pair.1).map { $0 + ($1 - $0) * k }
            }
        }

        for (i, c) in shown.enumerated() {
            inks[firstInk + i] = CGColor(srgbRed: c[0], green: c[1], blue: c[2], alpha: c[3])
        }
    }

    private let aspect: Double   // cell height divided by cell width
    private var time = 0.0
    private var dust: [Drifter] = []
    private let cycle = 48.0     // seconds: open, stay open, close
    private let closing = 7.0

    // Each cell's distance and angle from the middle never change.
    private var distances: [Double] = []
    private var angles: [Double] = []

    init(cols: Int, rows: Int, aspect: Double) {
        self.aspect = aspect
        super.init(cols: cols, rows: rows)
        let cx = Double(self.cols - 1) / 2, cy = Double(self.rows - 1) / 2
        for row in 0..<self.rows {
            for col in 0..<self.cols {
                let dx = Double(col) - cx
                let dy = (Double(row) - cy) * aspect
                distances.append((dx * dx + dy * dy).squareRoot())
                angles.append(atan2(dy, dx))
            }
        }
        inks += Array(repeating: rgb(0x000000), count: 10)
        dust = (0..<(self.cols * self.rows / 220)).map { _ in
            Drifter(x: .random(in: 0..<Double(self.cols)),
                    y: .random(in: 0..<Double(self.rows)),
                    speed: .random(in: 0.2...0.9), phase: .random(in: 0...6.28),
                    color: petalColors.randomElement()!)
        }
    }

    override func plant() {
        time = 0
        cycleIndex += 1
    }

    private func ease(_ x: Double) -> Double {
        let t = min(1, max(0, x))
        return t * t * (3 - 2 * t)
    }

    // The rows and columns that a circle of this radius can touch.
    private func box(_ radius: Double) -> (cols: ClosedRange<Int>, rows: ClosedRange<Int>) {
        let cx = Double(cols - 1) / 2, cy = Double(rows - 1) / 2
        let left = max(0, Int(cx - radius)), right = min(cols - 1, Int(cx + radius) + 1)
        let top = max(0, Int(cy - radius / aspect))
        let bottom = min(rows - 1, Int(cy + radius / aspect) + 1)
        return (left...right, top...bottom)
    }

    override func step(_ dt: Double) {
        time += dt
        if time >= cycle { plant() }
        updateColors(dt)
        clock += dt
        clear()
        drawDust(dt)
        drawFlower()
    }

    private func drawDust(_ dt: Double) {
        for i in dust.indices {
            dust[i].y -= dust[i].speed * dt
            if dust[i].y < 0 { dust[i].y = Double(rows - 1) }
            let d = dust[i]
            let glow = sin(clock * 1.3 + d.phase)
            if glow > 0.2 {
                put(Int(d.x), Int(d.y), glow > 0.9 ? "*" : ".", glow > 0.75 ? d.color : 13)
            }
        }
    }

    private func drawFlower() {
        let cx = Double(cols - 1) / 2, cy = Double(rows - 1) / 2
        // Distances are measured in column widths so the flower comes out round.
        let radius = min(Double(cols), Double(rows) * aspect) * 0.40
        let shut = ease((cycle - time) / closing)
        let breathe = 1 + sin(clock * 0.8) * 0.015

        for (n, layer) in layers.enumerated() {
            let open = ease((time - layer.delay) / 9) * shut
            let size = radius * layer.size * (0.12 + 0.88 * open) * breathe
            // Rings alternate their starting angle and twist as they unfold.
            let turn = Double(n) * 0.35 + clock * layer.spin + (1 - open) * 1.4
            let halfWidth = Double.pi / Double(layer.petals)
            // Closed petals are narrow and pointed; open ones are full.
            let depth = 0.65 - 0.25 * open

            let area = box(size)
            for row in area.rows {
                for col in area.cols {
                    let index = row * cols + col
                    let dist = distances[index]
                    if dist > size { continue }

                    let angle = angles[index] - turn
                    let wave = abs(cos(angle * Double(layer.petals) / 2))
                    let edge = size * (1 - depth + depth * pow(wave, 0.6))
                    if dist > edge { continue }

                    let r = dist / edge
                    // How far this cell is from the middle line of its petal.
                    let off = abs(remainder(angle, 2 * halfWidth))
                    let c: Character
                    if edge - dist < 1.5 { c = "@" }
                    else if off * dist < 0.7 && r > 0.45 { c = "|" }
                    else if r > 0.82 { c = ":" }
                    else if r > 0.68 { c = "." }
                    else if r > 0.52 { c = ":" }
                    else { c = "*" }
                    put(col, row, c, firstInk + n * 2 + (r > 0.66 ? 0 : 1))
                }
            }
        }

        // The golden centre: seeds laid out on a sunflower spiral.
        let heart = radius * 0.14 * ease((time - 4) / 6) * shut
        if heart < 1 { return }
        let middle = box(heart)
        for row in middle.rows {
            for col in middle.cols where distances[row * cols + col] <= heart {
                chars[row * cols + col] = 32
            }
        }
        let seeds = Int(heart * heart / 2)
        for i in 0..<seeds {
            let r = heart * (Double(i) / Double(seeds)).squareRoot()
            let a = Double(i) * 2.39996 + clock * 0.15
            let glint = sin(clock * 2 + Double(i)) > 0.85
            put(Int((cx + cos(a) * r).rounded()), Int((cy + sin(a) * r / aspect).rounded()),
                i % 3 == 0 ? "@" : "o", glint ? 6 : firstInk + (i % 2 == 0 ? 8 : 9))
        }
    }
}

// MARK: - Black hole with a glowing, swirling disk

final class BlackHole: Canvas {
    private let aspect: Double
    private var time = 0.0
    private var stars: [Drifter] = []
    private var matter: [Drifter] = []   // x = distance (in shadow radii), y = angle

    // Brightness ramp for characters, and colors from coolest to hottest.
    private let ramp: [Character] = Array(".:-=+*#%@")
    private let firstInk = palette.count   // seven heat colors live here in `inks`

    // A lit (or blanked) cell. Only the swirl changes from frame to frame.
    private struct Cell {
        var col = 0, row = 0
        var inside = false, ring = false, halo = false, disk = false, front = false
        var haloGain = 0.0, haloWarmth = 0.0, haloA = 0.0, haloB = 0.0
        var diskGain = 0.0, diskWarmth = 0.0, diskA = 0.0, diskB = 0.0
    }
    private var cells: [Cell] = []

    override func apply(option: String, animated: Bool) {
        let choice = HoleColor(rawValue: option) ?? .classic
        for (i, hex) in choice.heat.enumerated() { inks[firstInk + i] = rgb(hex) }
    }
    private let tilt = -0.14     // radians
    private let squash = 0.2     // how flat the disk looks from this angle

    init(cols: Int, rows: Int, aspect: Double) {
        self.aspect = aspect
        super.init(cols: cols, rows: rows)
        inks += Array(repeating: rgb(0x000000), count: 8)
        apply(option: HoleColor.classic.rawValue, animated: false)
        prepareCells()
        plant()
    }

    override func plant() {
        let w = Double(cols), h = Double(rows)
        stars = (0..<(cols * rows / 55)).map { _ in
            Drifter(x: .random(in: 0..<w), y: .random(in: 0..<h),
                    speed: .random(in: 0.5...2), phase: .random(in: 0...6.28),
                    color: Double.random(in: 0..<1) < 0.15 ? 4 : 13)
        }
        matter = (0..<70).map { _ in
            Drifter(x: .random(in: 1.5...5), y: .random(in: 0...6.28),
                    speed: .random(in: 0.7...1.3), phase: 0, color: 0)
        }
    }

    private var radius: Double { min(Double(cols), Double(rows) * aspect) * 0.14 }

    override func step(_ dt: Double) {
        time += dt
        clear()
        drawStars()
        drawHole()
        drawMatter(dt)
    }

    // Stars near the hole appear pushed outward, as gravity bends their light.
    private func drawStars() {
        let cx = Double(cols - 1) / 2, cy = Double(rows - 1) / 2
        let rs = radius
        for s in stars {
            let sx = (s.x + time * 0.35).truncatingRemainder(dividingBy: Double(cols))
            let dx = sx - cx, dy = (s.y - cy) * aspect
            let d = max(0.5, (dx * dx + dy * dy).squareRoot())
            let bent = (d + (d * d + 8 * rs * rs).squareRoot()) / 2
            let k = bent / d
            let glow = sin(time * s.speed + s.phase)
            if glow > -0.7 {
                put(Int((cx + dx * k).rounded()), Int((cy + dy * k / aspect).rounded()),
                    glow > 0.9 ? "*" : (glow > 0.4 ? "+" : "."), s.color)
            }
        }
    }

    private func prepareCells() {
        let cx = Double(cols - 1) / 2, cy = Double(rows - 1) / 2
        let rs = radius
        let cosT = cos(tilt), sinT = sin(tilt)

        for row in 0..<rows {
            for col in 0..<cols {
                let dx = Double(col) - cx
                let dy = (Double(row) - cy) * aspect
                // One extra column on each side so the hole doesn't look tall.
                let x = (dx * cosT + dy * sinT) / (rs + 1)
                let y = (dy * cosT - dx * sinT) / rs
                let d = (x * x + y * y).squareRoot()
                if d > 6 { continue }

                var cell = Cell()
                cell.col = col
                cell.row = row
                cell.inside = d <= 1
                cell.ring = abs(d - 1.04) * rs < 0.8

                // Light from the far side of the disk, bent over and under the hole.
                let reach = 1.12 + (y < 0 ? 0.75 : 0.35) * abs(y) / max(d, 0.01)
                if d > 1.06 && d < reach {
                    let fade = 1 - (d - 1.06) / (reach - 1.06)
                    let angle = atan2(y, x), spread = log(d * 1.7)
                    cell.halo = true
                    cell.haloGain = 0.25 + 0.75 * fade
                    cell.haloWarmth = fade
                    cell.haloA = 2 * angle + 9 * spread
                    cell.haloB = 5 * angle + 17 * spread
                }

                // The flat disk. Its near half passes in front of the shadow.
                let v = y / squash
                let r = (x * x + v * v).squareRoot()
                if r > 1.35 && r < 4.4 && (y > 0 || d > 1) {
                    let fade = min(1, (4.4 - r) / 2.6) * min(1, (r - 1.35) / 0.25)
                    let side = 1 - 0.3 * x / r   // the side turning toward us is brighter
                    let angle = atan2(v, x), spread = log(r)
                    cell.disk = true
                    cell.front = y > 0
                    cell.diskGain = fade * side
                    cell.diskWarmth = min(1, (4.4 - r) / 2.9 * side)
                    cell.diskA = 2 * angle + 9 * spread
                    cell.diskB = 5 * angle + 17 * spread
                }

                if cell.inside || cell.ring || cell.halo || cell.disk { cells.append(cell) }
            }
        }
    }

    private func drawHole() {
        // Two sets of spiral streaks turning at different speeds.
        let turnA = time * 2.2, turnB = time * 3.5
        func swirl(_ a: Double, _ b: Double) -> Double {
            0.72 + 0.2 * sin(a + turnA) + 0.13 * sin(b + turnB)
        }

        for cell in cells {
            var light = 0.0
            var warmth = 0.0

            if cell.halo {
                light = cell.haloGain * swirl(cell.haloA, cell.haloB)
                warmth = cell.haloWarmth
            }
            // The thin bright ring hugging the shadow.
            if cell.ring { light = 0.95; warmth = 0.95 }
            // Nothing escapes from inside.
            if cell.inside {
                light = 0
                chars[cell.row * cols + cell.col] = 32
                if lightBackground { put(cell.col, cell.row, "@", firstInk + 7) }
            }
            if cell.disk {
                let glow = cell.diskGain * swirl(cell.diskA, cell.diskB)
                if glow > light || (cell.front && glow > 0.12) {
                    light = glow
                    warmth = cell.diskWarmth
                }
            }

            if light < 0.08 { continue }
            let c = ramp[min(ramp.count - 1, Int(light * Double(ramp.count)))]
            let tone = min(6, max(0, Int(warmth * 7)))
            put(cell.col, cell.row, c, firstInk + tone)
        }
    }

    // Clumps of gas spiralling inward, speeding up as they get closer.
    private func drawMatter(_ dt: Double) {
        let cx = Double(cols - 1) / 2, cy = Double(rows - 1) / 2
        let rs = radius
        let cosT = cos(tilt), sinT = sin(tilt)

        for i in matter.indices {
            let r = matter[i].x
            matter[i].y += 2.6 * matter[i].speed / pow(r, 1.5) * dt
            matter[i].x -= 0.22 * matter[i].speed / r * dt
            if matter[i].x < 1.4 {
                matter[i].x = .random(in: 4...5.5)
                matter[i].y = .random(in: 0...6.28)
            }
            let m = matter[i]
            for k in 0..<4 {   // a short tail behind each clump
                let a = m.y - Double(k) * 0.07
                let x = cos(a) * m.x, y = sin(a) * m.x * squash
                if y < 0 && (x * x + y * y) < 1 { continue }   // hidden behind the hole
                let dx = x * (rs + 1) * cosT - y * rs * sinT
                let dy = x * (rs + 1) * sinT + y * rs * cosT
                put(Int((cx + dx).rounded()), Int((cy + dy / aspect).rounded()),
                    k == 0 ? "@" : (k == 1 ? "*" : "."),
                    firstInk + (m.x < 2.2 ? 6 : (m.x < 3.2 ? 5 : 3)))
            }
        }
    }
}

// MARK: - Petal Drift: petals gliding on a wind that swings side to side

final class PetalDrift: Canvas {
    private struct Petal {
        var x, y, phase, flip, flipSpeed, pace: Double
        let depth: Int          // 0 far, 1 middle, 2 near
        let shade: Int          // picks a color from the chosen set
    }

    private struct Streak {
        var x, y, pace: Double
    }

    // shapes[depth][frame]: the frames in order make a petal tumble.
    private let shapes: [[[String]]] = [
        [["."], [","], ["'"], ["`"]],
        [["(@@>"], [" .@'", "'   "], ["<==>"], ["'@. ", "   '"]],
        [[" .--. ", "(@@@@>", " '--' "],
         ["   .-,", " .@@/ ", "<@-'  "],
         ["      ", "<====>", "      "],
         [",-.   ", " \\@@. ", "  '-@>"]]
    ]

    private var time = 0.0
    private var petals: [Petal] = []
    private var streaks: [Streak] = []
    private var tints = PetalColor.mixed.colors

    override func apply(option: String, animated: Bool) {
        tints = (PetalColor(rawValue: option) ?? .mixed).colors
    }

    override init(cols: Int, rows: Int) {
        super.init(cols: cols, rows: rows)
        plant()
    }

    override func plant() {
        // Far petals come first so that nearer ones are drawn over them.
        let counts = [cols * rows / 110, cols * rows / 320, cols * rows / 900]
        petals = counts.enumerated().flatMap { entry -> [Petal] in
            let (depth, count) = entry
            return (0..<count).map { _ in
                Petal(x: .random(in: 0..<Double(cols)), y: .random(in: 0..<Double(rows)),
                      phase: .random(in: 0...6.28), flip: .random(in: 0..<4),
                      flipSpeed: .random(in: 0.7...2.2), pace: .random(in: 0.75...1.25),
                      depth: depth, shade: .random(in: 0..<420))
            }
        }
        streaks = (0..<max(5, rows / 6)).map { _ in
            Streak(x: .random(in: 0..<Double(cols)), y: .random(in: 0..<Double(rows)),
                   pace: .random(in: 0.7...1.4))
        }
    }

    // Positive blows right, negative blows left. It eases from one to the other.
    private var wind: Double {
        sin(time * 2 * Double.pi / 20) + 0.25 * sin(time * 0.9)
    }

    private func wrap(_ value: Double, _ size: Int, margin: Double) -> Double {
        let span = Double(size) + 2 * margin
        let shifted = (value + margin).truncatingRemainder(dividingBy: span)
        return (shifted < 0 ? shifted + span : shifted) - margin
    }

    override func step(_ dt: Double) {
        time += dt
        clear()
        let gust = wind
        drawStreaks(dt, gust)

        for i in petals.indices {
            let depth = Double(petals[i].depth)
            let phase = petals[i].phase
            // Nearer petals move faster, which gives a sense of depth.
            let speed = (5 + depth * 5) * petals[i].pace
            let sway = sin(time * 1.6 + phase) * (1.5 + depth)
            let fall = 0.5 + depth * 0.35
            let bob = sin(time * 2.1 + phase * 2) * (0.6 + depth * 0.4)

            petals[i].x = wrap(petals[i].x + (gust * speed + sway) * dt, cols, margin: 8)
            petals[i].y = wrap(petals[i].y + (fall + bob) * dt, rows, margin: 4)
            // Petals tumble faster in strong wind, and the other way when it turns.
            petals[i].flip += petals[i].flipSpeed * (gust + 0.25 * sin(time + phase)) * dt * 2

            let p = petals[i]
            let frame = ((Int(floor(p.flip)) % 4) + 4) % 4
            for (j, line) in shapes[p.depth][frame].enumerated() {
                text(Int(floor(p.x)), Int(floor(p.y)) + j, line, tints[p.shade % tints.count])
            }
        }
    }

    // Faint lines that make the wind itself visible.
    private func drawStreaks(_ dt: Double, _ gust: Double) {
        if abs(gust) < 0.35 { return }
        for i in streaks.indices {
            streaks[i].x = wrap(streaks[i].x + gust * 30 * streaks[i].pace * dt,
                                cols, margin: 16)
            let s = streaks[i]
            let y = s.y + sin(s.x * 0.08) * 1.5
            text(Int(floor(s.x)), Int(floor(y)),
                 abs(gust) > 0.75 ? "- -- ---~--- -- -" : "-  --  -", 13)
        }
    }
}

// MARK: - Rainstorm: diagonal rain and branching lightning on black

final class Rainstorm: Canvas {
    private struct Drop {
        var x, y, speed: Double
        let length: Int
        let shade: Int
    }

    private struct BoltCell {
        let x, y, stage: Int
        let char: Character
    }

    private let firstInk = palette.count
    private var drops: [Drop] = []
    private var time = 0.0
    private var strikeIn = Double.random(in: 2.5...6)
    private var strikeAge: Double?
    private var bolt: [BoltCell] = []
    private var boltMaxStage = 0

    override init(cols: Int, rows: Int) {
        super.init(cols: cols, rows: rows)
        inks += Array(repeating: rgb(0x000000), count: 4)
        apply(option: StormColor.electric.rawValue, animated: false)
        plant()
    }

    override func apply(option: String, animated: Bool) {
        let choice = StormColor(rawValue: option) ?? .electric
        for (i, hex) in choice.colors.enumerated() {
            inks[firstInk + i] = rgb(hex)
        }
    }

    override func plant() {
        time = 0
        strikeIn = Double.random(in: 2...5)
        strikeAge = nil
        bolt.removeAll(keepingCapacity: true)
        boltMaxStage = 0
        drops = (0..<max(45, cols * rows / 24)).map { _ in
            Drop(x: .random(in: 0..<Double(cols)),
                 y: .random(in: -6..<Double(rows)),
                 speed: .random(in: 12...20),
                 length: .random(in: 2...6),
                 shade: .random(in: 0..<3))
        }
    }

    override func step(_ dt: Double) {
        time += dt
        clear()

        // Shared positive drift keeps drops moving downwind together.
        let windSpeed = 8.5 + 2 * sin(time * 0.12)
        for i in drops.indices {
            drops[i].x += windSpeed * dt
            drops[i].y += drops[i].speed * dt
            let margin = Double(drops[i].length * 2)
            if drops[i].x > Double(cols) + margin {
                drops[i].x = -margin
            }
            if drops[i].y > Double(rows + drops[i].length) {
                drops[i].y = -Double(drops[i].length)
                drops[i].x = .random(in: 0..<Double(cols))
            }

            let drop = drops[i]
            for tail in 0..<drop.length {
                let x = Int(drop.x - windSpeed / drop.speed * Double(tail))
                let y = Int(drop.y - Double(tail))
                let character: Character = tail == 0 ? "'" :
                    (tail == drop.length - 1 ? "." : "\\")
                let color = firstInk + min(drop.shade + (tail == 0 ? 1 : 0), 2)
                put(x, y, character, color)
            }
        }

        if let age = strikeAge {
            strikeAge = age + dt < 3.2 ? age + dt : nil
        }
        strikeIn -= dt
        if strikeIn <= 0 {
            makeBolt()
            strikeAge = 0
            strikeIn = Double.random(in: 4...8)
        }
        if let age = strikeAge {
            let growTime = 1.5
            let growth = min(1, age / growTime)
            let easedGrowth = growth * growth
            let visibleStage = Int(Double(boltMaxStage) * easedGrowth)
            for cell in bolt where cell.stage <= visibleStage {
                put(cell.x, cell.y, cell.char, firstInk + 3)
            }
        }
    }

    private func makeBolt() {
        bolt.removeAll(keepingCapacity: true)
        var x = Int.random(in: (cols / 3)..<(max(cols / 3 + 1, cols * 2 / 3)))
        let startY = Int.random(in: 1...max(1, rows / 6))
        let maxLength = min(44, rows - startY - 1)
        let length = Int.random(in: max(8, maxLength * 2 / 3)...maxLength)

        for offset in 0..<length {
            let previousX = x
            x = min(cols - 1, max(0, x + Int.random(in: -2...2)))
            let character: Character = x > previousX ? "\\" : (x < previousX ? "/" : "|")
            bolt.append(BoltCell(x: x, y: startY + offset, stage: offset, char: character))
        }

        let branchRoots = [length / 4, length / 2, length * 3 / 4]
        for (branch, index) in branchRoots.enumerated() {
            let root = bolt[index]
            let towardEdge = root.x < cols / 2 ? 1 : -1
            let direction = branch.isMultiple(of: 2) ? towardEdge : -towardEdge
            let available = direction > 0 ? cols - root.x - 1 : root.x
            let branchLength = min(Int.random(in: 8...14), available)
            guard branchLength > 0 else { continue }
            for offset in 1...branchLength {
                let forkX = root.x + direction * offset
                let forkY = root.y + offset / 2
                let character: Character = offset.isMultiple(of: 2) ? "|" : (direction > 0 ? "\\" : "/")
                bolt.append(BoltCell(x: forkX, y: forkY,
                                     stage: index + offset, char: character))
            }
        }
        boltMaxStage = bolt.map(\.stage).max() ?? 0
    }
}

// MARK: - Japanese Landscape

final class JapaneseLandscape: Canvas {
    // Colors added after the shared palette.
    private enum Ink {
        static let roof = palette.count
        static let roofEdge = roof + 1
        static let wood = roof + 2
        static let woodLight = roof + 3
        static let plaster = roof + 4
        static let lantern = roof + 5
        static let lanternHi = roof + 6
        static let window = roof + 7
        static let windowAlt = roof + 8
        static let trunk = roof + 9
        static let stone = roof + 10
        static let path = roof + 11
        static let blossom = roof + 12
    }

    private struct Mote { var x: Double; var y: Double; var speed: Double; var phase: Double; var color: Int }
    private struct Cloud { var x: Double; let y: Int; let speed: Double; let art: [String] }
    private struct Glow { let cells: [Int]; let phase: Double }
    private struct Tuft { let index: Int; let a: UInt8; let b: UInt8; let phase: Double }
    private struct Spot { let x: Double; let y: Double; let phase: Double; let speed: Double }
    private struct Crown { let x: Double; let y: Double; let rx: Double; let ry: Double }

    private var theme = Theme.auto
    private(set) var mode = Theme.night
    private var tintedDay: Bool?
    private var fx: WeatherFX!
    private static let snowy: [Bool] = {
        var table = [Bool](repeating: false, count: 256)
        for i in 0...11 where i != 6 { table[i] = true }
        table[16] = true
        table[17] = true
        for ink in [Ink.roof, Ink.roofEdge, Ink.wood, Ink.woodLight, Ink.plaster,
                    Ink.trunk, Ink.stone, Ink.path, Ink.blossom] { table[ink] = true }
        return table
    }()
    private var time = 0.0

    // Everything that never moves is drawn once into these.
    private var baseChars: [UInt8] = []
    private var baseColors: [UInt8] = []
    private var solid: [Bool] = []          // building cells: nothing drifts over them

    private var glows: [Glow] = []
    private var lamps: [(index: Int, phase: Double)] = []
    private var tufts: [Tuft] = []
    private var sparkles: [(index: Int, phase: Double)] = []
    private var crowns: [Crown] = []
    private var petals: [Mote] = []
    private var clouds: [Cloud] = []
    private var stars: [Spot] = []
    private var flies: [Spot] = []

    private let cloudArt: [[String]] = [
        ["    .--.     ", " .-(    ).-.  ", "(___.__)___)  "],
        ["  .--.   ", "-(    )- ", "  `--'   "],
        ["   _.-~-._   ", " (         ) ", "  `-.___.-'  "]
    ]

    override init(cols: Int, rows: Int) {
        super.init(cols: cols, rows: rows)
        inks.append(contentsOf: [
            rgb(0xB9473F), rgb(0xE8C07A), rgb(0x8A5A3C), rgb(0xC48A5A), rgb(0x9C8B73),
            rgb(0xFF9F45), rgb(0xFFE08A), rgb(0xFFD27A), rgb(0xFFAE55), rgb(0x6B4533),
            rgb(0x9AA0A6), rgb(0xC9B48F), rgb(0xFFA8C8)
        ])
        fx = WeatherFX(self)
        plant()
    }

    override func apply(option: String, animated: Bool) {
        theme = Theme(rawValue: option) ?? .auto
        mode = theme.resolved
        tint(day: mode == .day && fx.cover < 0.5)
    }

    // Windows and lanterns look pale by day and glow once it darkens or the sky turns gray.
    private func tint(day: Bool) {
        inks[Ink.window] = rgb(day ? 0xF3E7C8 : 0xFFD27A)
        inks[Ink.windowAlt] = rgb(day ? 0xD9CBA6 : 0xFFAE55)
        inks[Ink.lantern] = rgb(day ? 0xE0713A : 0xFF9F45)
        inks[Ink.lanternHi] = rgb(day ? 0xF2A65A : 0xFFE08A)
        tintedDay = day
    }

    private func noise(_ x: Int, _ y: Int, _ salt: Int = 0) -> Int {
        var n = x &* 374761393 &+ y &* 668265263 &+ salt &* 1442695041
        n = (n ^ (n >> 13)) &* 1274126177
        return (n ^ (n >> 16)) & 0x7fffffff
    }

    // Row 0 stays empty so nothing sits under the menu bar.
    private func stamp(_ x: Int, _ y: Int, _ c: Character, _ color: Int, solid s: Bool = true) {
        guard x >= 0, x < cols, y >= 1, y < rows else { return }
        put(x, y, c, color)
        if s { solid[y * cols + x] = true }
    }

    private func stampText(_ x: Int, _ y: Int, _ t: String, _ color: Int, solid s: Bool = true) {
        var column = x
        for c in t {
            if c != " " { stamp(column, y, c, color, solid: s) }
            column += 1
        }
    }

    override func plant() {
        time = 0
        clear()
        for i in colors.indices { colors[i] = 0 }
        solid = Array(repeating: false, count: cols * rows)
        glows = []; lamps = []; tufts = []; sparkles = []; crowns = []

        let w = cols, h = rows, cx = Int(Double(cols) * 0.66)
        let gy = h - 4
        let hw0 = min(26, max(5, Int(Double(w) * 0.21)))
        let rx = max(4, Int(Double(w) * 0.17)), ry = max(3, Int(Double(h) * 0.2))
        let leftX = max(3, Int(Double(w) * 0.14)), rightX = min(w - 2, Int(Double(w) * 0.93))

        drawHills(gy)
        drawGround(cx: cx, gy: gy)
        drawTree(leftX, lean: 1, base: h - 3, rx: rx, ry: ry, salt: 1)
        drawTree(rightX, lean: -1, base: h - 3, rx: rx, ry: ry, salt: 2)
        drawBuilding(cx: cx, gy: gy, hw0: hw0)
        drawDecor(cx: cx, gy: gy, hw0: hw0, leftX: leftX, rightX: rightX)

        baseChars = chars
        baseColors = colors

        // Moving things.
        petals = (0..<max(8, w * h / 70)).map { _ in
            var p = Mote(x: Double.random(in: 0..<Double(w)), y: Double.random(in: 1..<Double(h - 1)),
                         speed: Double.random(in: 1.0...2.6), phase: Double.random(in: 0..<6.28),
                         color: [26, 7, 0, 6, 26][Int.random(in: 0..<5)])
            if let c = crowns.randomElement(), Bool.random() {
                p.x = c.x + Double.random(in: -c.rx...c.rx)
            }
            return p
        }
        clouds = (0..<max(2, w / 38)).map { _ in
            Cloud(x: Double.random(in: 0..<Double(w)), y: Int.random(in: 2...max(2, h / 5)),
                  speed: Double.random(in: 0.3...0.9), art: cloudArt.randomElement()!)
        }
        stars = (0..<max(6, w * h / 90)).map { _ in
            Spot(x: Double.random(in: 0..<Double(w)), y: Double.random(in: 1..<max(2, Double(h) * 0.4)),
                 phase: Double.random(in: 0..<6.28), speed: Double.random(in: 0.5...2))
        }
        flies = (0..<max(4, w / 18)).map { _ in
            Spot(x: Double.random(in: 0..<Double(w)), y: Double.random(in: Double(max(2, gy - 4))..<Double(max(gy - 3, gy))),
                 phase: Double.random(in: 0..<6.28), speed: Double.random(in: 0.4...1.0))
        }
    }

    // MARK: static scenery

    private func drawHills(_ gy: Int) {
        for x in 0..<cols {
            let fx = Double(x)
            let far = gy - 6 - Int(2.0 * sin(fx * 0.07 + 1.0) + 1.5 * sin(fx * 0.19))
            let near = gy - 3 - Int(1.5 * sin(fx * 0.11 + 4.0) + sin(fx * 0.3))
            stamp(x, far, "~", 16, solid: false)
            var y = far + 1
            while y < gy {
                if y == near { stamp(x, y, "^", 17, solid: false) }
                else if y > near { if noise(x, y, 4) % 4 == 0 { stamp(x, y, ".", 17, solid: false) } }
                else if noise(x, y, 6) % 3 == 0 { stamp(x, y, ":", 16, solid: false) }
                y += 1
            }
        }
    }

    private func drawGround(cx: Int, gy: Int) {
        let grass: [Character] = [",", "\"", "'", ",", ";"]
        for y in (gy + 1)..<rows {
            let depth = y - gy
            for x in 0..<cols {
                let n = noise(x, y, 5)
                let dist = abs(x - cx)
                if dist <= 2 + depth * 2 {
                    let edge = dist >= 1 + depth * 2
                    stamp(x, y, edge ? "#" : ((x + y) & 1 == 0 ? "=" : "-"), edge ? Ink.stone : Ink.path, solid: false)
                } else if n % 13 == 0 {
                    stamp(x, y, ",", [26, 7, 0, 6][(n / 13) % 4], solid: false)
                } else {
                    let c = grass[n % 5]
                    stamp(x, y, c, 8 + (n / 5) % 4, solid: false)
                    if n % 6 == 0 {
                        tufts.append(Tuft(index: y * cols + x, a: c.asciiValue ?? 44,
                                          b: UInt8(ascii: n % 12 == 0 ? "`" : ";"), phase: Double(n % 628) / 100))
                    }
                }
            }
        }
    }

    private func drawTree(_ tx: Int, lean: Int, base: Int, rx: Int, ry: Int, salt: Int) {
        let trunkH = max(4, rows * 3 / 8)
        func trunkX(_ k: Int) -> Int {
            tx + lean * Int((Double(k) * 0.16 + 1.6 * sin(Double(k) * 0.5)).rounded())
        }
        for k in 0..<trunkH {
            let y = base - k, x = trunkX(k)
            if k < 2 { stampText(x - 2, y, "/||\\", Ink.trunk, solid: false) }
            else { stampText(x - 1, y, k % 2 == 0 ? "(|" : "|)", Ink.trunk, solid: false) }
        }
        for kb in [trunkH * 6 / 10, trunkH * 8 / 10] where kb > 1 {
            let bx = trunkX(kb), by = base - kb
            for j in 1...4 {
                stamp(bx + lean * (j + 1), by - j, lean > 0 ? "/" : "\\", Ink.trunk, solid: false)
                stamp(bx - lean * (j + 1), by - j, lean > 0 ? "\\" : "/", Ink.trunk, solid: false)
            }
        }
        let ccx = trunkX(trunkH - 1) + lean * (rx / 3)
        let ccy = max(ry + 1, base - trunkH - ry / 2 + 1)
        crowns.append(Crown(x: Double(ccx), y: Double(ccy), rx: Double(rx), ry: Double(ry)))
        let marks: [Character] = ["@", "*", "o", "O", "&", "8", "%", "@", "*", "o"]
        for yy in (ccy - ry)...(ccy + ry) {
            let dy = Double(yy - ccy) / Double(ry)
            for xx in (ccx - rx)...(ccx + rx) {
                let dx = Double(xx - ccx) / Double(rx)
                let r2 = dx * dx + dy * dy
                if r2 > 1 { continue }
                if Double(noise(xx, yy, salt + 7) % 100) / 100 > 1.1 - 0.75 * r2 { continue }
                let n = noise(xx, yy, salt)
                let v = Double(n % 100) / 100 * 0.6 - dy * 0.5 + 0.1
                let color = v > 0.62 ? 6 : v > 0.42 ? 26 : v > 0.22 ? 7 : v > 0.05 ? Ink.blossom : 0
                stamp(xx, yy, marks[(n / 100) % marks.count], color, solid: false)
                if xx >= 0, xx < cols, yy >= 1, yy < rows, noise(xx, yy, salt + 3) % 13 == 0 {
                    sparkles.append((index: yy * cols + xx, phase: Double(n % 628) / 100))
                }
            }
        }
        for xx in (ccx - rx)...(ccx + rx) where noise(xx, 0, salt) % 4 == 0 {
            let dx = Double(xx - ccx) / Double(rx)
            let bottom = ccy + Int(Double(ry) * (1 - dx * dx).squareRoot())
            stamp(xx, bottom + 1, "'", 26, solid: false)
            if noise(xx, 1, salt) % 2 == 0 { stamp(xx, bottom + 2, ".", 26, solid: false) }
        }
    }

    private func drawBuilding(cx: Int, gy: Int, hw0: Int) {
        let tiers = min(3, max(1, (gy - 7) / 7))
        // stone foundation with a second course
        for x in (cx - hw0 - 4)...(cx + hw0 + 4) {
            stamp(x, gy, (x & 1) == 0 ? "#" : "=", Ink.stone)
        }
        for i in 0..<tiers {
            let hw = max(4, hw0 - i * max(3, hw0 / 4))
            let y0 = gy - 7 * (i + 1)
            drawRoof(cx: cx, y0: y0, hw: hw)
            drawBalcony(cx: cx, y: y0 + 3, hw: hw, tier: i)
            drawWalls(cx: cx, y: y0 + 4, hw: hw, tier: i)
        }
        let top = gy - 7 * tiers
        stamp(cx, top - 1, "|", Ink.roofEdge)
        stamp(cx, top - 2, "A", Ink.roofEdge)
        stamp(cx - 1, top - 1, "~", Ink.roofEdge)
        stamp(cx + 1, top - 1, "~", Ink.roofEdge)
    }

    private func drawRoof(cx: Int, y0: Int, hw: Int) {
        let ro = hw + 3
        let bands: [(half: Int, left: Character, right: Character, pat: [Character])] = [
            (max(1, ro - 5), "/", "\\", ["=", "^"]),
            (max(2, ro - 2), "/", "\\", ["#", "=", "#", "-"]),
            (ro, ".", ".", ["~", "-"])
        ]
        for (r, b) in bands.enumerated() {
            let y = y0 + r
            let edge = r == 2 ? Ink.roofEdge : Ink.roof
            for x in (cx - b.half)...(cx + b.half) {
                let k = x - (cx - b.half)
                if k == 0 { stamp(x, y, b.left, Ink.roofEdge) }
                else if x == cx + b.half { stamp(x, y, b.right, Ink.roofEdge) }
                else { stamp(x, y, b.pat[(k + r) % b.pat.count], edge) }
            }
        }
        // upturned eave tips and ridge ornaments
        stamp(cx - ro - 1, y0 + 2, "_", Ink.roofEdge)
        stamp(cx - ro - 2, y0 + 1, "\\", Ink.roofEdge)
        stamp(cx + ro + 1, y0 + 2, "_", Ink.roofEdge)
        stamp(cx + ro + 2, y0 + 1, "/", Ink.roofEdge)
        stamp(cx - bands[0].half, y0 - 1, "(", Ink.roofEdge)
        stamp(cx + bands[0].half, y0 - 1, ")", Ink.roofEdge)
    }

    private func drawBalcony(cx: Int, y: Int, hw: Int, tier: Int) {
        var lampXs = [cx - hw, cx + hw]
        if hw >= 8 { lampXs += [cx - hw / 2, cx + hw / 2] }
        if hw >= 12 { lampXs.append(cx) }
        for x in (cx - hw - 1)...(cx + hw + 1) {
            if lampXs.contains(x) {
                stamp(x, y, "O", Ink.lantern)
                if y >= 1, y < rows, x >= 0, x < cols {
                    lamps.append((index: y * cols + x, phase: Double(noise(x, tier, 8) % 628) / 100))
                }
            } else if (x - cx) % 3 == 0 {
                stamp(x, y, "|", Ink.wood)
            } else {
                stamp(x, y, "=", Ink.woodLight)
            }
        }
    }

    private func drawWalls(cx: Int, y: Int, hw: Int, tier: Int) {
        for r in 0..<3 {
            for x in (cx - hw)...(cx + hw) {
                if x == cx - hw || x == cx + hw { stamp(x, y + r, "|", Ink.wood) }
                else { stamp(x, y + r, noise(x, y + r, tier) % 3 == 0 ? ":" : ".", Ink.plaster) }
            }
        }
        let n = max(1, (2 * hw) / 7)
        let sx = cx - (n * 7 - 2) / 2
        let kinds: [[String]] = [
            ["+---+", "|#|#|", "+---+"],
            [" .-. ", "( # )", " '-' "],
            ["[=|=]", "[=|=]", "\"@\"@\""],
            [" /^\\ ", "|###|", "|###|"]
        ]
        for k in 0..<n {
            let x = sx + k * 7
            let door = tier == 0 && k == n / 2
            let art = door ? ["/---\\", "~~~~~", "|###|"] : kinds[(noise(k, tier, 3) + k) % 4]
            var cells: [Int] = []
            for (r, line) in art.enumerated() {
                var column = x
                for c in line {
                    let lit = c == "#" || c == "="
                    let color = lit ? Ink.window : c == "@" ? [0, 7][(k + r) % 2] : c == "\"" ? 9 : c == "~" ? Ink.roof : Ink.wood
                    stamp(column, y + r, c, color)
                    if lit, column >= 0, column < cols, y + r >= 1, y + r < rows { cells.append((y + r) * cols + column) }
                    column += 1
                }
            }
            if k < n - 1 { for r in 0..<3 { stamp(x + 5, y + r, "|", Ink.wood) } }
            glows.append(Glow(cells: cells, phase: Double(noise(k, tier, 9) % 628) / 100))
        }
    }

    // Stone lanterns, shrubs and fences in front of the trees.
    private func drawDecor(cx: Int, gy: Int, hw0: Int, leftX: Int, rightX: Int) {
        let toroGap = hw0 + 7
        if cols >= 44 {
            for side in [-1, 1] {
                let x = cx + side * toroGap
                if x < 3 || x > cols - 5 || (side > 0 && x > rightX - 7) { continue }
                stampText(x - 1, gy - 1, "/^\\", Ink.stone)
                stampText(x - 1, gy, "|O|", Ink.stone)
                stampText(x - 1, gy + 1, "_|_", Ink.stone)
                stamp(x, gy, "O", Ink.lantern)
                lamps.append((index: gy * cols + x, phase: Double(x)))
            }
            // low bamboo fence between the left tree and the lantern
            let a = leftX + 4, b = cx - toroGap - 3
            if b - a >= 5 {
                for x in a...b {
                    let post = x % 3 == 0
                    stamp(x, gy - 1, post ? "+" : "=", post ? Ink.wood : Ink.woodLight, solid: false)
                    if post { stamp(x, gy, "|", Ink.wood, solid: false) }
                }
            }
        }
        // azalea bushes
        let bush = [" .o*o. ", "(@*@o*)", "\"\"\"\"\"\"\""]
        for bx in [cx - hw0 - 15, cx + hw0 + 5] where bx >= 3 && bx < cols - 4 {
            for (j, line) in bush.enumerated() {
                var column = bx - 3
                for c in line {
                    let n = noise(column, j, 11)
                    if c != " " { stamp(column, rows - 3 + j, c, "@*o".contains(c) ? [0, 7, 5, 26][n % 4] : 9, solid: false) }
                    column += 1
                }
            }
        }
    }

    // MARK: animation

    override func step(_ dt: Double) {
        time += dt
        mode = theme.resolved
        fx.update(dt)
        let bright = mode == .day && fx.cover < 0.5
        if tintedDay != bright { tint(day: bright) }
        chars = baseChars
        colors = baseColors
        fx.settleSnow(self, accepts: JapaneseLandscape.snowy)

        drawSky(dt)
        fx.drawOvercast(self)
        for g in glows {
            let c = UInt8(sin(time * 0.9 + g.phase) > 0.55 ? Ink.windowAlt : Ink.window)
            for i in g.cells { colors[i] = c }
        }
        for l in lamps {
            let f = sin(time * 2.3 + l.phase) + 0.5 * sin(time * 5.7 + l.phase * 2)
            colors[l.index] = UInt8(f > 0.4 ? Ink.lanternHi : Ink.lantern)
        }
        for t in tufts where !solid[t.index] && baseChars[t.index] == t.a {
            chars[t.index] = sin(time * 1.6 + t.phase) > 0 ? t.a : t.b
        }
        for s in sparkles where !solid[s.index] && sin(time * 1.3 + s.phase) > 0.9 {
            chars[s.index] = UInt8(ascii: "*")
            colors[s.index] = 6
        }
        if mode != .day && fx.cover < 0.5 {
            for f in flies where sin(time * 2 + f.phase) > -0.2 {
                let x = f.x + sin(time * f.speed + f.phase) * 4
                let y = f.y + sin(time * f.speed * 1.3 + f.phase * 2) * 1.5
                skyPut(Int(x.rounded()), Int(y.rounded()), sin(time * 6 + f.phase) > 0 ? "*" : ".", 15)
            }
        }
        drawPetals(dt)
        fx.drawPrecipitation(self, skip: solid, dt: dt)
    }

    // Only fills cells the scenery left empty, so the sky stays behind everything.
    private func skyPut(_ x: Int, _ y: Int, _ c: Character, _ color: Int) {
        guard x >= 0, x < cols, y >= 1, y < rows, chars[y * cols + x] == 32 else { return }
        put(x, y, c, color)
    }

    private func drawSky(_ dt: Double) {
        let skyOpen = fx.cover < 0.5      // sun, moon and stars hide behind weather
        let ox = Int(Double(cols) * 0.68) - 2
        let orb: [String]
        let orbColor: Int
        switch mode {
        case .day:
            orb = sin(time * 1.5) > 0 ? ["\\ | /", "-(O)-", "/ | \\"] : ["- | -", "-(O)-", "- | -"]
            orbColor = 14
        case .dusk:
            orb = ["\\|/", "-O-", "/|\\"]
            orbColor = 1
        default:
            orb = [" .-. ", "( o )", " '-' "]
            orbColor = 14
        }
        for (j, line) in orb.enumerated() where skyOpen {
            var column = ox
            for c in line {
                if c != " " { skyPut(column, 2 + j, c, orbColor) }
                column += 1
            }
        }
        if mode != .day && skyOpen {
            for (i, s) in stars.enumerated() where mode == .night || i % 2 == 0 {
                let g = sin(time * s.speed + s.phase)
                if g > -0.5 {
                    skyPut(Int(s.x), Int(s.y), g > 0.85 ? "*" : (g > 0.3 ? "+" : "."), g > 0.3 ? 12 : 13)
                }
            }
        }
        for i in clouds.indices {
            clouds[i].x += clouds[i].speed * dt
            let width = Double(clouds[i].art[0].count)
            if clouds[i].x > Double(cols) { clouds[i].x = -width }
            let x0 = Int(clouds[i].x.rounded(.down))
            for (j, line) in clouds[i].art.enumerated() {
                var column = x0
                for c in line {
                    if c != " " { skyPut(column, clouds[i].y + j, c, 13) }
                    column += 1
                }
            }
        }
    }

    private func drawPetals(_ dt: Double) {
        let wind = 0.6 + 0.5 * sin(time * 0.17)
        for i in petals.indices {
            petals[i].y += petals[i].speed * dt
            petals[i].x += wind * petals[i].speed * 0.5 * dt
            if petals[i].y >= Double(rows - 1) || petals[i].x > Double(cols + 2) {
                if let c = crowns.randomElement() {
                    petals[i].x = c.x + Double.random(in: -c.rx...c.rx)
                    petals[i].y = c.y + Double.random(in: 0...c.ry)
                } else {
                    petals[i].x = Double.random(in: 0..<Double(cols))
                    petals[i].y = 1
                }
            }
            let x = Int((petals[i].x + sin(time * 1.3 + petals[i].phase) * 1.4).rounded())
            let y = Int(petals[i].y)
            guard x >= 0, x < cols, y >= 1, y < rows, !solid[y * cols + x] else { continue }
            let shapes: [Character] = [",", "'", "`", "."]
            put(x, y, shapes[Int(time * 4 + petals[i].phase * 3) & 3], petals[i].color)
        }
    }
}

// MARK: - Starry Sky

enum StarColor: String, CaseIterable {
    case classic = "Classic"
    case ice = "Ice Blue"
    case gold = "Golden"
    case aurora = "Aurora"
    case rose = "Rose"
    case confetti = "Confetti"

    // Seven indices into the palette. Repeats make a color more common.
    var colors: [Int] {
        switch self {
        case .classic:  return [6, 6, 6, 27, 2, 26, 4]
        case .ice:      return [6, 27, 27, 4, 22, 6, 21]
        case .gold:     return [2, 14, 14, 25, 6, 1, 14]
        case .aurora:   return [23, 22, 15, 10, 6, 3, 23]
        case .rose:     return [26, 7, 26, 0, 6, 28, 3]
        case .confetti: return [0, 1, 2, 23, 4, 3, 7]
        }
    }
}

final class StarrySky: Canvas {
    private struct Star {
        let x: Int
        let y: Int
        let size: Int          // 0 small, 1 medium, 2 large with rays
        let slot: Int          // which of the seven colors
        let rate: Double       // twinkle speed
        let phase: Double
        let slow: Double       // slow fade of the whole star
        let slowPhase: Double
    }

    private struct Meteor {
        var x: Double
        var y: Double
        let vx: Double
        let vy: Double
        let slot: Int
    }

    // The faint Milky Way is drawn in these, after the shared palette.
    private enum Ink {
        static let deep = palette.count
        static let mid = deep + 1
        static let core = deep + 2
    }

    private var tint = StarColor.classic.colors
    private var stars: [Star] = []
    private var meteors: [Meteor] = []
    private var baseChars: [UInt8] = []
    private var baseColors: [UInt8] = []
    private var time = 0.0
    private var nextShot = 2.0
    private var nextShower = Double.random(in: 30...60)
    private var showerLeft = 0
    private var showerGap = 0.0
    private var showerDir = 1.0

    override func apply(option: String, animated: Bool) {
        tint = (StarColor(rawValue: option) ?? .classic).colors
    }

    override init(cols: Int, rows: Int) {
        super.init(cols: cols, rows: rows)
        inks.append(contentsOf: [rgb(0x2E3A70), rgb(0x4A5A9E), rgb(0x8A78C8)])
        plant()
    }

    private func noise(_ x: Int, _ y: Int, _ salt: Int = 0) -> Int {
        var n = x &* 374761393 &+ y &* 668265263 &+ salt &* 1442695041
        n = (n ^ (n >> 13)) &* 1274126177
        return (n ^ (n >> 16)) & 0x7fffffff
    }

    override func plant() {
        time = 0
        nextShot = 2
        nextShower = Double.random(in: 30...60)
        showerGap = 0
        showerDir = 1
        clear()
        for i in colors.indices { colors[i] = 0 }
        let w = cols, h = rows
        let marks: [Character] = [".", ":", ".", "'", ","]

        // A soft diagonal band of distant stars, from lower left to upper right.
        for y in 1..<h {
            for x in 0..<w {
                let fx = Double(x)
                let line = Double(h) * 0.85 - Double(h) * 0.75 * fx / Double(w) + 2 * sin(fx * 0.15)
                let d = (Double(y) - line) / (Double(h) * 0.15)
                let density = exp(-d * d)
                guard Double(noise(x, y) % 100) / 100 < density * 0.55 else { continue }
                put(x, y, marks[noise(x, y, 2) % marks.count],
                    density > 0.65 ? Ink.core : density > 0.3 ? Ink.mid : Ink.deep)
            }
        }
        baseChars = chars
        baseColors = colors

        stars = (0..<max(10, w * h / 26)).map { _ in
            let roll = Double.random(in: 0..<1)
            let size = roll < 0.07 ? 2 : roll < 0.35 ? 1 : 0
            return Star(x: Int.random(in: 0..<w), y: Int.random(in: 1..<h), size: size,
                        slot: Int.random(in: 0..<7),
                        rate: size == 2 ? Double.random(in: 0.5...1.4) : Double.random(in: 1.0...3.2),
                        phase: Double.random(in: 0..<6.28),
                        slow: Double.random(in: 0.05...0.3), slowPhase: Double.random(in: 0..<6.28))
        }
        meteors = []
        showerLeft = 0
    }

    override func step(_ dt: Double) {
        time += dt
        chars = baseChars
        colors = baseColors
        for s in stars { draw(s) }
        updateMeteors(dt)
    }

    private func plot(_ x: Int, _ y: Int, _ c: Character, _ color: Int) {
        if y >= 1 { put(x, y, c, color) }
    }

    private func draw(_ s: Star) {
        let g = 0.5 + 0.5 * sin(time * s.rate + s.phase)
        let i = g * (0.7 + 0.3 * sin(time * s.slow + s.slowPhase))
        let ink = tint[s.slot % tint.count]
        switch s.size {
        case 0:
            if i > 0.35 { plot(s.x, s.y, i > 0.85 ? "+" : ".", i > 0.6 ? ink : 13) }
        case 1:
            if i > 0.15 {
                if i < 0.4 { plot(s.x, s.y, ".", 13) }
                else if i < 0.65 { plot(s.x, s.y, "+", ink) }
                else { plot(s.x, s.y, "*", i < 0.9 ? ink : 12) }
            }
        default:
            plot(s.x, s.y, i < 0.3 ? "+" : "*", i < 0.3 ? 13 : i < 0.88 ? ink : 12)
            if i > 0.45 {
                plot(s.x - 1, s.y, "-", ink)
                plot(s.x + 1, s.y, "-", ink)
            }
            if i > 0.55 {
                plot(s.x, s.y - 1, "|", ink)
                plot(s.x, s.y + 1, "|", ink)
            }
            if i > 0.8 {
                plot(s.x - 2, s.y, "-", 13)
                plot(s.x + 2, s.y, "-", 13)
                plot(s.x, s.y - 2, ".", 13)
                plot(s.x, s.y + 2, ".", 13)
            }
        }
    }

    private func spawn(dir: Double) {
        let w = Double(cols), h = Double(rows)
        let speed = Double.random(in: 42...80)
        let x = dir > 0 ? Double.random(in: -4...(w * 0.65)) : Double.random(in: (w * 0.35)...(w + 4))
        meteors.append(Meteor(x: x, y: Double.random(in: 1...max(2, h * 0.45)),
                              vx: dir * speed, vy: speed * Double.random(in: 0.28...0.45),
                              slot: Int.random(in: 0..<7)))
    }

    private func updateMeteors(_ dt: Double) {
        // A lone shooting star now and then, and rarely a short shower.
        nextShot -= dt
        if nextShot <= 0 {
            spawn(dir: Bool.random() ? 1 : -1)
            nextShot = Double.random(in: 4...11)
        }
        nextShower -= dt
        if nextShower <= 0 && showerLeft == 0 {
            showerLeft = Int.random(in: 6...10)
            showerDir = Bool.random() ? 1 : -1
            showerGap = 0
            nextShower = Double.random(in: 45...90)
        }
        if showerLeft > 0 {
            showerGap -= dt
            if showerGap <= 0 {
                spawn(dir: showerDir)
                showerLeft -= 1
                showerGap = Double.random(in: 0.12...0.45)
            }
        }

        for i in meteors.indices {
            meteors[i].x += meteors[i].vx * dt
            meteors[i].y += meteors[i].vy * dt
            let m = meteors[i]
            let ink = tint[m.slot % tint.count]
            for k in 0..<12 {
                let back = Double(k) * 0.02
                let c: Character = k == 0 ? "@" : k < 3 ? "*" : k < 6 ? "+" : "."
                plot(Int((m.x - m.vx * back).rounded()), Int((m.y - m.vy * back).rounded()), c,
                     k == 0 ? 12 : k < 5 ? ink : 13)
            }
        }
        meteors.removeAll { $0.x < -25 || $0.x > Double(cols) + 25 || $0.y > Double(rows) + 4 }
    }
}

// MARK: - Planets

enum PlanetLook: String, CaseIterable {
    case natural = "Natural"
    case vivid = "Vivid"
    case mono = "Monochrome"

    // Re-colors a hex value for this look.
    func tweak(_ hex: Int) -> Int {
        guard self != .natural else { return hex }
        let r = Double((hex >> 16) & 0xFF), g = Double((hex >> 8) & 0xFF), b = Double(hex & 0xFF)
        let l = 0.3 * r + 0.59 * g + 0.11 * b
        let k = self == .vivid ? 1.5 : 0.0
        func c(_ v: Double) -> Int { Int(max(0, min(255, l + (v - l) * k))) }
        return c(r) << 16 | c(g) << 8 | c(b)
    }
}

enum PlanetBody: String, CaseIterable {
    case mercury = "Mercury"
    case venus = "Venus"
    case earth = "Earth"
    case mars = "Mars"
    case jupiter = "Jupiter"
    case uranus = "Uranus"
    case neptune = "Neptune"

    // Four materials of four shades each, dark to light.
    var materials: [[Int]] {
        switch self {
        case .mercury: return [[0x2A2A2E, 0x55545A, 0x8A8890, 0xC4C2C8]]
        case .venus: return [[0x4A2E0C, 0x8A5A1C, 0xD09A3A, 0xF7DC8A]]
        case .earth: return [[0x08224A, 0x0F3F85, 0x1F6FC4, 0x6FB5F0], [0x1F4D2B, 0x3B7D3A, 0x7FA04A, 0xC2B26B], [0x6A7585, 0xA9B4C4, 0xDDE5EE, 0xFFFFFF], [0x8FA6B8, 0xC8DAE8, 0xEAF3FA, 0xFFFFFF]]
        case .mars: return [[0x2B0E06, 0x6A2A14, 0xB5502A, 0xE08A5A], [0x1A0A05, 0x3F1A0E, 0x7A3419, 0xA85A34], [0x8C8C94, 0xC8C8D0, 0xE8E8F0, 0xFFFFFF]]
        case .jupiter: return [[0x6B5A44, 0xA8906C, 0xD8C39B, 0xF6EAD0], [0x3A2418, 0x6B4228, 0x9A6238, 0xC48A55], [0x5A3418, 0x9A5E2C, 0xCE8B48, 0xEDB571], [0x4A140C, 0x8C2A18, 0xC4452A, 0xE8795A]]
        case .uranus: return [[0x2B5560, 0x4E8F9C, 0x86C9D2, 0xD3F4F6]]
        case .neptune: return [[0x0A1650, 0x1C3A9E, 0x3A68E0, 0x8FB4FF], [0x6A7FB0, 0xA9BCE8, 0xDDE8FF, 0xFFFFFF], [0x050B2E, 0x0B1A66, 0x16308F, 0x2A4DC0]]
        }
    }

    var halo: Int {
        switch self {
        case .mercury: return -1
        case .venus: return 0xFFD27A
        case .earth: return 0x5BA8FF
        case .mars: return 0xE08A5A
        case .jupiter: return -1
        case .uranus: return 0x9FE8F0
        case .neptune: return 0x4A7BFF
        }
    }

    // Three shades for rings, if the planet has any.
    var ring: [Int] {
        switch self {
        case .mercury: return []
        case .venus: return []
        case .earth: return []
        case .mars: return []
        case .jupiter: return []
        case .uranus: return [0x5A7F88, 0x8FB8C0, 0xD0F0F4]
        case .neptune: return []
        }
    }

    // Ring segments: inner radius, outer radius, density (in planet radii).
    var ringBands: [(Double, Double, Double)] {
        switch self {
        case .mercury: return []
        case .venus: return []
        case .earth: return []
        case .mars: return []
        case .jupiter: return []
        case .uranus: return [(1.5, 1.7, 0.6), (1.8, 2.0, 0.8), (2.1, 2.3, 1.0)]
        case .neptune: return []
        }
    }

    // Orbit radius in planet radii, speed, start angle, glyph.
    var moons: [(orbit: Double, speed: Double, phase: Double, glyph: Character)] {
        switch self {
        case .mercury: return []
        case .venus: return []
        case .earth: return [(2.5, 0.35, 0.5, "o")]
        case .mars: return [(1.8, 1.6, 0.0, "."), (2.5, 0.9, 2.0, "o")]
        case .jupiter: return [(1.45, 2.0, 0.3, "o"), (1.7, 1.3, 1.8, "o"), (1.95, 0.8, 3.6, "O"), (2.25, 0.45, 5.0, "o")]
        case .uranus: return [(2.5, 0.5, 1.0, "o"), (2.8, 0.3, 4.0, "o")]
        case .neptune: return [(2.6, -0.5, 2.0, "o")]
        }
    }

    // Tilt of the spin axis on screen.
    var tilt: Double {
        switch self {
        case .mercury: return -0.25
        case .venus: return -0.1
        case .earth: return -0.41
        case .mars: return -0.44
        case .jupiter: return -0.05
        case .uranus: return -1.3
        case .neptune: return -0.5
        }
    }

    // Radians per second.
    var spin: Double {
        switch self {
        case .mercury: return 0.05
        case .venus: return -0.04
        case .earth: return 0.12
        case .mars: return 0.11
        case .jupiter: return 0.2
        case .uranus: return -0.08
        case .neptune: return 0.1
        }
    }

    // Planet radius as a fraction of the screen.
    var size: Double {
        switch self {
        case .mercury: return 0.26
        case .venus: return 0.32
        case .earth: return 0.32
        case .mars: return 0.28
        case .jupiter: return 0.38
        case .uranus: return 0.2
        case .neptune: return 0.27
        }
    }
}
final class Planet: Canvas {
    // Everything that depends only on the grid is worked out once in plant().
    private struct Cell {
        let index: Int
        let d: Double          // distance from the planet's center, in planet radii
        let light: Double      // fixed sunlight on the disk
        let limb: Double       // darker toward the edge
        let lat: Double
        let lon: Double        // longitude before the planet's spin is added
        let ringT: Double      // radius in the ring plane (0 = no ring here)
        let ringDensity: Double
        let ang: Double
        let front: Bool        // true where rings pass in front of the planet
        let halo: Double       // atmosphere glow just outside the disk
    }

    private struct Star {
        let x: Int
        let y: Int
        let speed: Double
        let phase: Double
        let color: Int
    }

    private let body: PlanetBody
    private let aspect: Double
    private let base = palette.count        // 16 surface inks, then halo, then 3 ring inks
    private let squash = 0.28
    private var look = PlanetLook.natural
    private var radius = 1.0
    private var centerX = 0.0
    private var centerY = 0.0
    private var cells: [Cell] = []
    private var stars: [Star] = []
    private var time = 0.0

    private let ramp: [Character] = [":", ":", "+", "+", "*", "*", "#", "%", "@"]
    private let ringRamp: [Character] = [".", "-", "-", "=", "=", "=", "~", "~"]

    init(cols: Int, rows: Int, aspect: Double, body: PlanetBody) {
        self.body = body
        self.aspect = aspect
        super.init(cols: cols, rows: rows)
        inks.append(contentsOf: [CGColor](repeating: rgb(0), count: 20))
        apply(option: PlanetLook.natural.rawValue, animated: false)
        plant()
    }

    override func apply(option: String, animated: Bool) {
        look = PlanetLook(rawValue: option) ?? .natural
        var hexes: [Int] = []
        for m in 0..<4 { hexes += m < body.materials.count ? body.materials[m] : [0, 0, 0, 0] }
        hexes.append(max(0, body.halo))
        hexes += body.ring.count == 3 ? body.ring : [0, 0, 0]
        for (i, hex) in hexes.enumerated() { inks[base + i] = rgb(look.tweak(hex)) }
    }

    private func noise(_ x: Int, _ y: Int, _ salt: Int = 0) -> Int {
        var n = x &* 374761393 &+ y &* 668265263 &+ salt &* 1442695041
        n = (n ^ (n >> 13)) &* 1274126177
        return (n ^ (n >> 16)) & 0x7fffffff
    }

    private func ringDensity(_ t: Double) -> Double {
        var d = 0.0
        for band in body.ringBands where t >= band.0 && t < band.1 { d = max(d, band.2) }
        return d * (0.78 + 0.22 * sin(t * 53))
    }

    override func plant() {
        let w = Double(cols), h = Double(rows)
        centerX = (w - 1) / 2
        centerY = (h - 1) / 2
        radius = min(w, h * aspect) * body.size
        let ct = cos(body.tilt), st = sin(body.tilt)
        let inc = 0.28, ci = cos(inc), si = sin(inc)
        let len = (0.45 * 0.45 + 0.40 * 0.40 + 0.80 * 0.80).squareRoot()
        let lx = -0.45 / len, ly = -0.40 / len, lz = 0.80 / len

        cells = []
        for row in 0..<rows {
            for col in 0..<cols {
                let x = Double(col) - centerX, y = (Double(row) - centerY) * aspect
                let u = x * ct + y * st, v = y * ct - x * st
                let rv = v / squash
                let d = (x * x + y * y).squareRoot() / radius
                let t = (u * u + rv * rv).squareRoot() / radius
                let dens = ringDensity(t)
                if d > 1.08 && dens <= 0 { continue }
                var light = 0.0, limb = 1.0, lat = 0.0, lon = 0.0, halo = 0.0
                if d <= 1 {
                    let nx = x / radius, ny = y / radius, nz = max(0, 1 - d * d).squareRoot()
                    light = max(0, nx * lx + ny * ly + nz * lz)
                    limb = 0.65 + 0.35 * nz
                    let un = nx * ct + ny * st, vn = ny * ct - nx * st
                    let v2 = vn * ci - nz * si, z2 = vn * si + nz * ci
                    lat = asin(max(-1, min(1, -v2)))
                    lon = atan2(un, z2)
                } else if d < 1.08 && body.halo >= 0 {
                    let lit = max(0, (x * lx + y * ly) / (radius * d) + 0.25)
                    halo = (1 - (d - 1) / 0.08) * lit
                }
                cells.append(Cell(index: row * cols + col, d: d, light: light, limb: limb, lat: lat, lon: lon,
                                  ringT: dens > 0 ? t : 0, ringDensity: dens, ang: atan2(rv, u),
                                  front: v > 0, halo: halo))
            }
        }

        stars = (0..<max(10, cols * rows / 55)).map { _ in
            Star(x: Int.random(in: 0..<cols), y: Int.random(in: 1..<rows),
                 speed: Double.random(in: 0.5...2), phase: Double.random(in: 0..<6.28),
                 color: Int.random(in: 0..<8) == 0 ? [4, 2, 26][Int.random(in: 0..<3)] : -1)
        }
    }

    // MARK: surfaces

    // A smooth pattern that repeats around the planet. Whole-number longitude
    // multiples keep it seamless.
    private func wave(_ lat: Double, _ lon: Double, _ s: Double) -> Double {
        (sin(lon * 2 + s) * cos(lat * 2.5 + s * 0.7) + 0.8 * sin(lon * 3 - s * 1.3) * sin(lat * 3.5 + s)
            + 0.6 * sin(lon * 5 + s * 0.5) * cos(lat * 4.5 - s) + 0.5 * sin(lon * 7 + s) * sin(lat * 6 + 2 * s)) / 1.6
    }

    private func wrapAngle(_ a: Double) -> Double { atan2(sin(a), cos(a)) }

    // Which material is here, and how bright its texture is (0...1).
    private func surface(_ lat: Double, _ lon: Double) -> (m: Int, v: Double) {
        switch body {
        case .mercury:
            let c = sin(lon * 9) * sin(lat * 11 + 1)
            if c > 0.8 { return (0, 0.9) }
            if c < -0.8 { return (0, 0.12) }
            return (0, 0.5 + 0.3 * wave(lat, lon, 1))
        case .venus:
            let s = sin(lat * 7 + 1.6 * sin(lon * 2 + lat * 4 - time * 0.25))
            return (0, 0.62 + 0.3 * s + 0.1 * wave(lat, lon, 2))
        case .earth:
            if abs(lat) > 1.2 { return (3, 1) }
            let cloud = wave(lat, lon + time * 0.05, 7)
            if cloud > 0.5 { return (2, 0.85 + 0.3 * (cloud - 0.5)) }
            if wave(lat, lon, 3) + 0.25 * sin(lat * 3) > 0.15 { return (1, 0.5 + 0.3 * wave(lat, lon, 9)) }
            return (0, 0.3 + 0.1 * wave(lat, lon, 5))
        case .mars:
            if abs(lat) > 1.3 { return (2, 1) }
            let w = wave(lat, lon, 11)
            if w > 0.28 { return (1, 0.5 + 0.2 * w) }
            return (0, 0.62 + 0.2 * wave(lat, lon, 13))
        case .jupiter:
            let dl = wrapAngle(lon - 1.0)
            let e = (dl / 0.42) * (dl / 0.42) + ((lat + 0.38) / 0.16) * ((lat + 0.38) / 0.16)
            if e < 1 { return (3, 0.6 + 0.4 * (1 - e)) }
            let band = sin(lat * 13 + 0.6 * sin(lat * 37) + 0.25 * sin(lon * 3 + time * 0.4 + lat * 9))
            return (band > 0.3 ? 0 : (band < -0.3 ? 1 : 2), 0.55 + 0.3 * band + 0.08 * wave(lat, lon, 15))
        case .uranus:
            return (0, 0.62 + 0.12 * sin(lat * 9 + 0.5 * sin(lon * 2 + time * 0.2)))
        case .neptune:
            let dl = wrapAngle(lon - 2.2)
            let e = (dl / 0.5) * (dl / 0.5) + ((lat + 0.35) / 0.2) * ((lat + 0.35) / 0.2)
            if e < 1 { return (2, 0.3) }
            if wave(lat, lon, 17) > 0.6 { return (1, 0.9) }
            return (0, 0.5 + 0.2 * sin(lat * 10 + 0.4 * sin(lon * 3)) + 0.1 * wave(lat, lon, 19))
        }
    }

    // MARK: animation

    override func step(_ dt: Double) {
        time += dt
        clear()
        let spin = time * body.spin

        for c in cells {
            let x = c.index % cols, y = c.index / cols
            if c.d <= 1 {
                let s = surface(c.lat, c.lon + spin)
                let v = min(1, (c.light * 0.82 + 0.14) * (0.45 + 0.65 * s.v) * c.limb)
                put(x, y, ramp[min(8, Int(v * 9.5))], base + s.m * 4 + min(3, Int(v * 4.4)))
            } else if c.halo > 0.15 {
                put(x, y, c.halo > 0.6 ? ":" : ".", base + 16)
            }
            // Rings pass behind the planet on the far side, in front on the near side.
            if c.ringT > 0 && (c.front || c.d > 1) {
                let phase = c.ang * 3 + c.ringT * 7 - time * 0.9 / pow(c.ringT, 1.5)
                let light = c.ringDensity * (0.75 + 0.25 * sin(phase))
                if light > 0.12 {
                    if light > 0.5 && noise(x, y, Int(time * 4)) % 160 == 0 {
                        put(x, y, "*", 6)
                    } else {
                        put(x, y, ringRamp[min(7, Int(light * 8))], base + 17 + min(2, Int(light * 3.2)))
                    }
                }
            }
        }

        for m in body.moons { drawMoon(orbit: m.orbit, angle: m.phase + time * m.speed * 0.16, glyph: m.glyph) }

        // Stars only fill what the planet left empty.
        for s in stars {
            let g = sin(time * s.speed + s.phase)
            guard g > -0.3, chars[s.y * cols + s.x] == 32 else { continue }
            put(s.x, s.y, g > 0.85 ? "*" : (g > 0.3 ? "+" : "."), s.color >= 0 ? s.color : (g > 0.3 ? 12 : 13))
        }
    }

    private func drawMoon(orbit: Double, angle: Double, glyph: Character) {
        let ct = cos(body.tilt), st = sin(body.tilt)
        let u = orbit * radius * cos(angle), v = orbit * radius * squash * sin(angle)
        let x = u * ct - v * st, y = u * st + v * ct
        if v < 0 && (x * x + y * y).squareRoot() < radius { return }    // behind the planet
        put(Int((centerX + x).rounded()), Int((centerY + y / aspect).rounded()), glyph, 6)
    }
}

// MARK: - Saturn

enum SaturnColor: String, CaseIterable {
    case classic = "Classic Gold"
    case ice = "Ice Giant"
    case rust = "Rust"
    case violet = "Violet Haze"
    case mono = "Monochrome"

    // Seven colors for the planet, from the dark side to the brightest band.
    var planet: [Int] {
        switch self {
        case .classic: return [0x2A1A0A, 0x5C3B14, 0x8F5F22, 0xC08A3A, 0xE0B25E, 0xF3D58F, 0xFFF0C8]
        case .ice:     return [0x0B1F33, 0x16405F, 0x2A6A8F, 0x4C9CC0, 0x84CAE0, 0xBFE8F2, 0xF2FCFF]
        case .rust:    return [0x2B0F08, 0x5A2112, 0x8D3A1E, 0xC25A2B, 0xE88646, 0xF7B87E, 0xFFE3C4]
        case .violet:  return [0x1A0F2E, 0x3B1F63, 0x6636A0, 0x9558D6, 0xC48BF0, 0xE4BDFA, 0xFBEBFF]
        case .mono:    return [0x1C1C1C, 0x3E3E3E, 0x666666, 0x929292, 0xBEBEBE, 0xE0E0E0, 0xFFFFFF]
        }
    }

    // Five colors for the rings, from thin dust to bright ice.
    var ring: [Int] {
        switch self {
        case .classic: return [0x5E4B33, 0x8C7556, 0xBFA57C, 0xE4CFA6, 0xFFF3DA]
        case .ice:     return [0x3C5566, 0x5F8196, 0x93B6C8, 0xCBE2EC, 0xF4FBFF]
        case .rust:    return [0x5A3A30, 0x8A5E4A, 0xBC8A6C, 0xE3BC9A, 0xFFE9D6]
        case .violet:  return [0x4A3A66, 0x75609A, 0xA68DC8, 0xD3C0EC, 0xF6EEFF]
        case .mono:    return [0x444444, 0x707070, 0x9C9C9C, 0xCCCCCC, 0xF5F5F5]
        }
    }
}

final class Saturn: Canvas {
    // Everything that depends only on the grid is worked out once in plant().
    private struct Cell {
        let index: Int
        let d: Double          // distance from the planet's center, in planet radii
        let light: Double      // fixed sunlight on the planet
        let band: Double       // latitude, curved a little so bands wrap the globe
        let u: Double          // position along the rings
        let ringT: Double      // radius in the ring plane, in planet radii (0 = no ring here)
        let ringDensity: Double
        let ang: Double
        let front: Bool        // true where the rings pass in front of the planet
    }

    private struct Star {
        let x: Int
        let y: Int
        let speed: Double
        let phase: Double
        let color: Int
    }

    private let aspect: Double
    private let base = palette.count        // planet ramp base...base+6, rings base+7...base+11
    private let tilt = -0.32
    private let squash = 0.28
    private var radius = 1.0
    private var centerX = 0.0
    private var centerY = 0.0
    private var cells: [Cell] = []
    private var stars: [Star] = []
    private var time = 0.0

    private let ramp: [Character] = [":", ":", "+", "+", "*", "*", "#", "%", "@"]
    private let ringRamp: [Character] = [".", "-", "-", "=", "=", "=", "~", "~"]

    init(cols: Int, rows: Int, aspect: Double) {
        self.aspect = aspect
        super.init(cols: cols, rows: rows)
        inks.append(contentsOf: [CGColor](repeating: rgb(0), count: 12))
        apply(option: SaturnColor.classic.rawValue, animated: false)
        plant()
    }

    override func apply(option: String, animated: Bool) {
        let c = SaturnColor(rawValue: option) ?? .classic
        for (i, hex) in (c.planet + c.ring).enumerated() { inks[base + i] = rgb(hex) }
    }

    private func noise(_ x: Int, _ y: Int, _ salt: Int = 0) -> Int {
        var n = x &* 374761393 &+ y &* 668265263 &+ salt &* 1442695041
        n = (n ^ (n >> 13)) &* 1274126177
        return (n ^ (n >> 16)) & 0x7fffffff
    }

    // Density of the rings at radius t: C ring, bright B ring, Cassini gap, A ring, Encke gap.
    private func density(_ t: Double) -> Double {
        let d: Double
        switch t {
        case ..<1.25: d = 0
        case ..<1.4:  d = 0.3
        case ..<1.7:  d = 1.0
        case ..<1.76: d = 0
        case ..<1.93: d = 0.7
        case ..<1.96: d = 0.1
        case ..<2.05: d = 0.7
        default:      d = 0
        }
        return d * (0.78 + 0.22 * sin(t * 53))
    }

    override func plant() {
        let w = Double(cols), h = Double(rows)
        centerX = (w - 1) / 2
        centerY = (h - 1) / 2
        radius = min(w, h * aspect) * 0.26
        let ct = cos(tilt), st = sin(tilt)
        let len = (0.45 * 0.45 + 0.40 * 0.40 + 0.80 * 0.80).squareRoot()
        let lx = -0.45 / len, ly = -0.40 / len, lz = 0.80 / len

        cells = []
        for row in 0..<rows {
            for col in 0..<cols {
                let x = Double(col) - centerX, y = (Double(row) - centerY) * aspect
                let u = x * ct + y * st, v = y * ct - x * st
                let rv = v / squash
                let d = (x * x + y * y).squareRoot() / radius
                let t = (u * u + rv * rv).squareRoot() / radius
                let dens = density(t)
                if d > 1 && dens <= 0 { continue }
                var light = 0.0
                if d <= 1 {
                    let nz = max(0, 1 - d * d).squareRoot()
                    light = max(0, x / radius * lx + y / radius * ly + nz * lz)
                }
                cells.append(Cell(index: row * cols + col, d: d, light: light,
                                  band: v / radius + 0.15 * (u / radius) * (u / radius), u: u / radius,
                                  ringT: dens > 0 ? t : 0, ringDensity: dens, ang: atan2(rv, u), front: v > 0))
            }
        }

        stars = (0..<max(10, cols * rows / 55)).map { _ in
            Star(x: Int.random(in: 0..<cols), y: Int.random(in: 1..<rows),
                 speed: Double.random(in: 0.5...2), phase: Double.random(in: 0..<6.28),
                 color: Int.random(in: 0..<8) == 0 ? [4, 2, 26][Int.random(in: 0..<3)] : -1)
        }
    }

    override func step(_ dt: Double) {
        time += dt
        clear()

        for c in cells {
            if c.d <= 1 {
                // Banded gas with slow clouds, lit from the upper left.
                let band = 0.5 + 0.5 * sin(c.band * 10 + 0.5 * sin(c.band * 27) + c.u * 0.3 + time * 0.12)
                let limb = 0.6 + 0.4 * max(0, 1 - c.d * c.d).squareRoot()
                let b = (c.light * (0.65 + 0.35 * band) * 0.7 + 0.3) * limb
                put(c.index % cols, c.index / cols, ramp[min(8, Int(b * 9))], base + min(6, Int(b * 7.4)))
            }
            // Rings pass behind the planet on the far side, in front on the near side.
            if c.ringT > 0 && (c.front || c.d > 1) {
                let phase = c.ang * 3 + c.ringT * 7 - time * 0.9 / pow(c.ringT, 1.5)
                let light = c.ringDensity * (0.5 + 0.25 + 0.25 * sin(phase))
                if light > 0.12 {
                    let x = c.index % cols, y = c.index / cols
                    if light > 0.5 && noise(x, y, Int(time * 4)) % 160 == 0 {
                        put(x, y, "*", 6)
                    } else {
                        put(x, y, ringRamp[min(7, Int(light * 8))], base + 7 + min(4, Int(light * 5.2)))
                    }
                }
            }
        }

        drawMoon(orbit: 3.0, angle: time * 0.16, glyph: "O")
        drawMoon(orbit: 3.6, angle: 2.0 - time * 0.1, glyph: "o")

        // Stars only fill what the planet and rings left empty.
        for s in stars {
            let g = sin(time * s.speed + s.phase)
            guard g > -0.3, chars[s.y * cols + s.x] == 32 else { continue }
            put(s.x, s.y, g > 0.85 ? "*" : (g > 0.3 ? "+" : "."), s.color >= 0 ? s.color : (g > 0.3 ? 12 : 13))
        }
    }

    private func drawMoon(orbit: Double, angle: Double, glyph: Character) {
        let ct = cos(tilt), st = sin(tilt)
        let u = orbit * radius * cos(angle), v = orbit * radius * squash * sin(angle)
        let x = u * ct - v * st, y = u * st + v * ct
        if v < 0 && (x * x + y * y).squareRoot() < radius { return }    // hidden behind Saturn
        put(Int((centerX + x).rounded()), Int((centerY + y / aspect).rounded()), glyph, 6)
    }
}

// MARK: - The Canopy: an empty swing under willow leaves, beside a lake

enum CanopyLight: String, CaseIterable {
    case morning = "Morning"
    case midday = "Midday"
    case golden = "Golden Hour"
    case evening = "Evening"

    // Multiplies every channel of every color, so the whole scene shifts at once.
    var tint: (r: Double, g: Double, b: Double) {
        switch self {
        case .morning: return (1.0, 1.0, 1.0)
        case .midday:  return (1.06, 1.08, 1.0)
        case .golden:  return (1.18, 0.98, 0.70)
        case .evening: return (0.55, 0.66, 0.98)
        }
    }

    // How visible the shafts of sunlight are.
    var shafts: Double {
        switch self {
        case .morning: return 1.0
        case .midday:  return 0.55
        case .golden:  return 1.25
        case .evening: return 0.45
        }
    }
}

final class Canopy: Canvas {
    // Each scene color is a short ramp from dark to light, stored after the shared palette.
    private enum Ramp {
        static let foliage = palette.count      // 7: forest shadow to lime and yellow-green
        static let willow = foliage + 7         // 4: the hanging fronds
        static let glow = willow + 4            // 3: sky through the leaves
        static let trunk = glow + 3             // 4
        static let water = trunk + 4            // 5: far side to sunlit
        static let haze = water + 5             // 3: misty blue-grey hills
        static let grass = haze + 3             // 5: shadow to sunlit
        static let sparkle = grass + 5          // 2
        static let rope = sparkle + 2           // 3: rope, plank, underside of the plank
        static let shaft = rope + 3             // 1: shafts of light

        static let groups: [(Int, Int)] = [(foliage, 7), (willow, 4), (glow, 3), (trunk, 4), (water, 5),
                                           (haze, 3), (grass, 5), (sparkle, 2), (rope, 3), (shaft, 1)]

        static let hexes: [Int] = [
            0x0A2410, 0x123D1B, 0x1C5E27, 0x2E8B3A, 0x5FB834, 0x9BD93F, 0xD3EB5A,
            0x7FA82E, 0xA5CB3C, 0xC6E05A, 0xE0EF86,
            0x8FD9D6, 0xCBF5F2, 0xF2FFFF,
            0x3B2414, 0x5C3B22, 0x82573A, 0xB08558,
            0x0E5560, 0x137B86, 0x1FA3A8, 0x3CC8C4, 0x7EE6E0,
            0x4B5C70, 0x6A7C92, 0x8C9DB2,
            0x0E3318, 0x1B6029, 0x32A044, 0x68CC48, 0xA4E65A,
            0xFFFFFF, 0xCFFFFC,
            0xF4E6C0, 0xE8C47E, 0xB88445,
            0xBCDCD2
        ]
    }

    private enum K {
        static let none: UInt8 = 0
        static let canopy: UInt8 = 1
        static let gap: UInt8 = 2
        static let trunk: UInt8 = 3
        static let haze: UInt8 = 4
        static let water: UInt8 = 5
        static let grass: UInt8 = 6
    }

    private struct Strand {
        let x, top, end: Int
        let phase: Double
        let seed: Int
        let tone: Int
    }

    private struct Sparkle {
        let x, y: Int
        let phase, rate: Double
        let tint: Int
    }

    private struct Leaf {
        var x, y, vy, phase: Double
        let shade: Int
    }

    // Fresh leaves and shaded foliage choose characters from these, dark to light.
    private static let leafSets: [[UInt8]] = ["#%&@", "%&8@", "8o%&", "o8*&", "*o\"^", "\"^~*", "'\"`~"].map { Array($0.utf8) }
    private static let grassSets: [[UInt8]] = ["#%&\"", "\"vw%", "\"^vy", "\"',^", "'\".,"].map { Array($0.utf8) }
    private static let strandChars: [UInt8] = Array("|!l:i".utf8)
    private static let gaps: [(x: Double, y: Double, rx: Double, ry: Double)] = [
        (0.10, 0.06, 0.07, 0.07), (0.22, 0.12, 0.045, 0.06), (0.05, 0.22, 0.035, 0.07), (0.30, 0.04, 0.05, 0.045)
    ]

    private var light = CanopyLight.morning
    private var time = 0.0
    private var baseChar: [UInt8] = []
    private var baseInk: [UInt8] = []
    private var kind: [UInt8] = []
    private var phase: [Float] = []
    private var strands: [Strand] = []
    private var sparkles: [Sparkle] = []
    private var leaves: [Leaf] = []
    private var swingX = 0
    private var branchY = 0

    override init(cols: Int, rows: Int) {
        super.init(cols: cols, rows: rows)
        inks.append(contentsOf: Ramp.hexes.map { rgb($0) })
        plant()
    }

    override func apply(option: String, animated: Bool) {
        light = CanopyLight(rawValue: option) ?? .morning
        let t = light.tint
        for (k, hex) in Ramp.hexes.enumerated() {
            func channel(_ shift: Int, _ m: Double) -> CGFloat {
                CGFloat(min(1, Double((hex >> shift) & 0xFF) / 255 * m))
            }
            inks[Ramp.foliage + k] = CGColor(srgbRed: channel(16, t.r), green: channel(8, t.g),
                                             blue: channel(0, t.b), alpha: 1)
        }
    }

    private func noise(_ x: Int, _ y: Int, _ salt: Int = 0) -> Int {
        var n = x &* 374761393 &+ y &* 668265263 &+ salt &* 1442695041
        n = (n ^ (n >> 13)) &* 1274126177
        return (n ^ (n >> 16)) & 0x7fffffff
    }

    // Which light is chosen, so the view knows when to repaint its background.
    var lightIndex: Int { CanopyLight.allCases.firstIndex(of: light) ?? 0 }

    // The smooth gradient behind the text, bottom to top: green, blue, then nearly black.
    var backdropColors: [CGColor] {
        let t = light.tint
        func graded(_ hex: Int) -> CGColor {
            func channel(_ shift: Int, _ m: Double) -> CGFloat {
                CGFloat(min(1, Double((hex >> shift) & 0xFF) / 255 * m))
            }
            return CGColor(srgbRed: channel(16, t.r), green: channel(8, t.g), blue: channel(0, t.b), alpha: 1)
        }
        return [graded(0x0F3019), graded(0x0A2C48), graded(0x03060B)]
    }

    private func unit(_ x: Int, _ y: Int, _ salt: Int = 0) -> Double {
        Double(noise(x, y, salt) % 1000) / 1000
    }

    // How far down the leaves reach, as a fraction of the height. They spill in from both top corners.
    private func canopyDepth(_ fx: Double) -> Double {
        var d = 0.22 + 0.06 * sin(fx * 9 + 1) + 0.035 * sin(fx * 23 + 2)
        d += max(0, 0.24 - fx) * 0.55
        d += max(0, fx - 0.80) * 1.0
        return d
    }

    private func lit(_ ink: UInt8, _ by: Int) -> UInt8 {
        let v = Int(ink)
        for (start, count) in Ramp.groups where v >= start && v < start + count {
            return UInt8(min(start + count - 1, v + by))
        }
        return ink
    }

    private func set(_ x: Int, _ y: Int, _ ch: UInt8, _ ink: Int) {
        guard x >= 0, x < cols, y >= 0, y < rows else { return }
        chars[y * cols + x] = ch
        colors[y * cols + x] = UInt8(ink)
    }

    override func plant() {
        time = 0
        let n = cols * rows
        let c = Double(cols), r = Double(rows)
        baseChar = Array(repeating: 32, count: n)
        baseInk = Array(repeating: 0, count: n)
        kind = Array(repeating: K.none, count: n)
        phase = (0..<n).map { _ in Float.random(in: 0..<6.28) }
        swingX = Int(c * 0.52)
        branchY = Int(r * 0.31)
        var waterCells: [Int] = [], patchCells: [Int] = []

        for y in 0..<rows {
            for x in 0..<cols {
                let fx = Double(x) / c, fy = Double(y) / r
                let i = y * cols + x
                let u = unit(x, y)
                let h = noise(x, y, 3)

                // Leaves.
                let depth = canopyDepth(fx)
                var leafy = fy < depth + (u - 0.5) * 0.04
                if leafy && fy > depth - 0.025 && u > 0.62 { leafy = false }
                if leafy {
                    var hole = 2.0
                    for g in Canopy.gaps {
                        let d = ((fx - g.x) / g.rx) * ((fx - g.x) / g.rx) + ((fy - g.y) / g.ry) * ((fy - g.y) / g.ry)
                        hole = min(hole, d)
                    }
                    if hole < 1 {
                        kind[i] = K.gap
                        baseInk[i] = UInt8(Ramp.glow + (hole < 0.35 ? 2 : (hole < 0.7 ? 1 : 0)))
                        baseChar[i] = Array(".:',".utf8)[h % 4]
                        continue
                    }
                    let blob = 0.5 + 0.25 * sin(fx * 17 + fy * 11) + 0.25 * sin(fx * 9 - fy * 19 + 1.3)
                    let sun = (1 - fx) * 0.35 + (1 - min(1, fy / max(depth, 0.05))) * 0.3
                    let v = blob * 0.55 + sun + (u - 0.5) * 0.35
                    let shade = max(0, min(6, Int(v * 6.5)))
                    kind[i] = K.canopy
                    baseInk[i] = UInt8(Ramp.foliage + shade)
                    baseChar[i] = Canopy.leafSets[shade][h % 4]
                    continue
                }

                // The trunk on the right edge, and the branch the swing hangs from.
                let trunkEdge = 0.895 + 0.012 * sin(fy * 7 + 1) - (fy > 0.78 ? (fy - 0.78) * 0.38 : 0)
                let branch = (y == branchY || y == branchY + 1) && fx >= 0.47
                if fx >= trunkEdge || branch {
                    kind[i] = K.trunk
                    if branch && fx < trunkEdge {
                        let top = y == branchY
                        baseInk[i] = UInt8(Ramp.trunk + (top ? (u > 0.4 ? 2 : 3) : (u > 0.5 ? 1 : 0)))
                        baseChar[i] = top ? (u > 0.5 ? 61 : 35) : (u > 0.5 ? 35 : 37)
                    } else {
                        let edge = (fx - trunkEdge) * c
                        let shade = edge < 1.5 ? 3 : (edge < 3 ? (u > 0.5 ? 2 : 1) : (u > 0.85 ? 1 : 0))
                        baseInk[i] = UInt8(Ramp.trunk + shade)
                        let grain = Int(u * 100)
                        baseChar[i] = grain < 40 ? 124 : (grain < 65 ? 35 : (grain < 80 ? 37 : (grain < 90 ? 33 : 108)))
                    }
                    continue
                }

                let hill = 0.31 + 0.03 * sin(fx * 5 + 2) + 0.015 * sin(fx * 13)
                let shore = 0.72 + 0.02 * sin(fx * 7) + (u - 0.5) * 0.02

                if fy >= shore {
                    // Grass: sunlit strips along the light, shadow pools under the tree.
                    let strip = sin((Double(x) - Double(y) * 0.7) * 0.55)
                    var shade = strip > 0.8 ? 4 : (strip > 0.2 ? 3 : 2)
                    let pool1 = ((fx - 0.80) / 0.28) * ((fx - 0.80) / 0.28) + ((fy - 0.88) / 0.22) * ((fy - 0.88) / 0.22)
                    let pool2 = ((fx - 0.43) / 0.10) * ((fx - 0.43) / 0.10) + ((fy - 0.93) / 0.06) * ((fy - 0.93) / 0.06)
                    if pool2 < 1 { shade = 0 } else if pool1 < 0.5 { shade = 0 } else if pool1 < 1 { shade = 1 }
                    if u > 0.9 { shade += 1 } else if u < 0.1 { shade -= 1 }
                    shade = max(0, min(4, shade))
                    kind[i] = K.grass
                    baseInk[i] = UInt8(Ramp.grass + shade)
                    baseChar[i] = Canopy.grassSets[shade][h % 4]
                } else if fy >= 0.41 {
                    // The lake: darker on the far side, with a sunlit patch low and left of center.
                    let t = (fy - 0.41) / max(0.01, shore - 0.41)
                    var shade = max(0, min(4, Int(t * 4.2 + (u - 0.5) * 1.2)))
                    let gx = (fx - 0.35) / 0.15, gy = (fy - 0.58) / 0.075
                    let glow = 1 - (gx * gx + gy * gy).squareRoot()
                    if glow > 0.45 { shade = 4 } else if glow > 0 { shade = max(shade, 3) }
                    kind[i] = K.water
                    baseInk[i] = UInt8(Ramp.water + shade)
                    baseChar[i] = 126
                    waterCells.append(i)
                    if glow > 0 { patchCells.append(i) }
                } else if fy >= hill {
                    // Hills and far trees in soft focus.
                    kind[i] = K.haze
                    let near = fy - hill < 0.03
                    baseInk[i] = UInt8(Ramp.haze + (near ? 2 : (u > 0.5 ? 1 : 0)))
                    baseChar[i] = near ? 46 : Array(".:-:".utf8)[h % 4]
                } else if fy > hill - 0.10 && u < 0.22 {
                    kind[i] = K.haze
                    baseInk[i] = UInt8(Ramp.haze)
                    baseChar[i] = 46
                }
            }
        }

        // Long fronds hang down the left, a few short ones from the branch on the right.
        strands.removeAll()
        for x in 0..<Int(c * 0.36) {
            if noise(x, 0, 11) % 100 >= 62 { continue }
            let fx = Double(x) / c
            let top = max(0, Int(canopyDepth(fx) * r) - 2)
            let u = unit(x, 1, 12)
            let end = min(rows - 1, max(top + 4, Int(r * (0.34 + 0.13 * u))))
            strands.append(Strand(x: x, top: top, end: end, phase: Double(noise(x, 2, 13) % 628) / 100,
                                  seed: noise(x, 3, 14) % 5, tone: 1 + (u > 0.5 ? 1 : 0)))
        }
        for x in Int(c * 0.72)..<Int(c * 0.88) {
            if noise(x, 0, 21) % 100 >= 45 { continue }
            let top = branchY + 2
            strands.append(Strand(x: x, top: top, end: min(rows - 1, top + 3 + noise(x, 1, 22) % 6),
                                  phase: Double(noise(x, 2, 23) % 628) / 100,
                                  seed: noise(x, 3, 24) % 5, tone: 1 + noise(x, 4, 25) % 2))
        }

        // Sparkles on the water, most of them in the sunlit patch.
        sparkles.removeAll()
        let total = max(20, cols * rows / 55)
        for k in 0..<total {
            let pool = (k % 5 < 3 && !patchCells.isEmpty) ? patchCells : waterCells
            guard let cell = pool.randomElement() else { break }
            sparkles.append(Sparkle(x: cell % cols, y: cell / cols, phase: .random(in: 0..<6.28),
                                    rate: .random(in: 0.8...2.4), tint: k % 3 == 0 ? 1 : 0))
        }

        leaves = (0..<max(3, cols * rows / 1200)).map { _ in
            Leaf(x: .random(in: 0..<c), y: .random(in: 0..<(r * 0.7)), vy: .random(in: 0.8...1.6),
                 phase: .random(in: 0..<6.28), shade: .random(in: 0...2))
        }
    }

    override func step(_ dt: Double) {
        time += dt
        let n = cols * rows
        for i in 0..<n {
            switch kind[i] {
            case K.canopy:
                let s = sin(time * 0.55 + Double(phase[i]))
                let shade = Int(baseInk[i]) - Ramp.foliage + (s > 0.85 ? 1 : (s < -0.85 ? -1 : 0))
                chars[i] = baseChar[i]
                colors[i] = UInt8(Ramp.foliage + max(0, min(6, shade)))
            case K.gap:
                let p = sin(time * 0.9 + Double(phase[i]))
                chars[i] = baseChar[i]
                colors[i] = baseInk[i] + (p > 0.6 && Int(baseInk[i]) < Ramp.glow + 2 ? 1 : 0)
            case K.water:
                let v = sin(Double(i % cols) * 0.45 + Double(i / cols) * 1.3 - time * 1.6 + Double(phase[i]) * 0.3)
                chars[i] = v > 0.35 ? 126 : (v > -0.35 ? 45 : 61)
                colors[i] = baseInk[i]
            default:
                chars[i] = baseChar[i]
                colors[i] = baseInk[i]
            }
        }

        drawShafts()

        for s in sparkles {
            let v = sin(time * s.rate + s.phase)
            if v > 0.55 {
                set(s.x, s.y, v > 0.9 ? 42 : (v > 0.75 ? 43 : 46), Ramp.sparkle + s.tint)
            }
        }

        for s in strands {
            let span = max(1, s.end - s.top)
            for y in s.top...max(s.top, s.end) where y >= 0 && y < rows {
                let prog = Double(y - s.top) / Double(span)
                let sway = sin(time * 0.7 + s.phase + Double(y) * 0.07) * (0.3 + 1.2 * prog)
                let ch: UInt8 = y == s.end ? 46 : (y > s.end - 2 ? 58 : Canopy.strandChars[(y + s.seed) % 5])
                set(s.x + Int(sway.rounded()), y, ch, Ramp.willow + min(3, s.tone + (prog > 0.55 ? 1 : 0)))
            }
        }

        drawLeaves(dt)
        drawSwing()

        // A single speck of dust above the deepest shadow.
        set(Int(Double(cols) * 0.44), Int(Double(rows) * 0.90 + sin(time * 0.8) * 0.8) - 2, 46, Ramp.sparkle)
    }

    // Pale beams slant down from the upper left. Some start at the holes in the
    // leaves, and where a beam crosses foliage it only glimpses through in places.
    private func drawShafts() {
        let strength = light.shafts
        var beams: [(center: Double, width: Double, start: Int, sway: Double)] = []
        for g in Canopy.gaps {
            beams.append((Double(cols) * g.x - Double(rows) * g.y * 0.8, 2.5 + g.rx * 30,
                          Int(Double(rows) * g.y), 0.012))
        }
        let broad: [(Double, Double)] = [(0.36, 6.0), (0.62, 3.5), (0.10, 4.0)]
        for (fx, width) in broad {
            beams.append((Double(cols) * fx, width, 0, 0.04))
        }
        for (index, beam) in beams.enumerated() {
            let breath = 0.65 + 0.35 * sin(time * 0.35 + Double(index) * 1.7)
            let center = beam.center + sin(time * 0.07 + Double(index) * 2) * Double(cols) * beam.sway
            for y in max(0, beam.start)..<rows {
                let mid = center + Double(y) * 0.8
                let lo = max(0, Int(mid - beam.width)), hi = min(cols - 1, Int(mid + beam.width))
                if lo > hi { continue }
                let fade = max(0.35, 1 - Double(y - beam.start) / (Double(rows) * 0.9))
                for x in lo...hi {
                    let flicker = 0.75 + 0.25 * sin(Double(y) * 0.45 + Double(x) * 0.2 + time * 0.6)
                    let k = (1 - abs(Double(x) - mid) / beam.width) * breath * strength * flicker * fade
                    if k < 0.3 { continue }
                    let i = y * cols + x
                    switch kind[i] {
                    case K.canopy:
                        if noise(x, y, 9) % 100 < 55 { colors[i] = lit(colors[i], k > 0.7 ? 3 : 2) }
                    case K.water, K.grass, K.haze:
                        colors[i] = lit(colors[i], k > 0.75 ? 2 : 1)
                    case K.none:
                        if k > 0.5 && noise(x, y, 5) % 3 == 0 {
                            chars[i] = k > 0.8 ? 58 : 46
                            colors[i] = UInt8(Ramp.shaft)
                        }
                    default:
                        break
                    }
                }
            }
        }
    }

    // A few leaves loosen and drift down across the scene.
    private func drawLeaves(_ dt: Double) {
        for i in leaves.indices {
            leaves[i].y += leaves[i].vy * dt
            leaves[i].x += (1.2 + sin(time * 1.3 + leaves[i].phase) * 2.2) * dt
            if leaves[i].y > Double(rows) * 0.74 || leaves[i].x > Double(cols) {
                leaves[i].x = .random(in: 0..<Double(cols) * 0.8)
                leaves[i].y = Double(rows) * 0.25
            }
            let l = leaves[i]
            let frame = Int(time * 2 + l.phase * 3) % 3
            set(Int(l.x), Int(l.y), frame == 0 ? 39 : (frame == 1 ? 44 : 34), Ramp.willow + l.shade + 1)
        }
    }

    // Two pale ropes and a plank, swaying very slightly.
    private func drawSwing() {
        let top = branchY + 2
        let seatY = max(top + 6, Int(Double(rows) * 0.77))
        let theta = 0.085 * sin(time * 0.75) + 0.03 * sin(time * 1.9 + 1)
        let slope = tan(theta)
        var seatCenter = swingX
        for y in top..<seatY {
            let off = Int((Double(y - top) * slope).rounded())
            seatCenter = swingX + off
            let ch: UInt8 = y % 2 == 0 ? 58 : 46
            set(seatCenter - 3, y, ch, Ramp.rope)
            set(seatCenter + 3, y, ch, Ramp.rope)
        }
        text(seatCenter - 4, seatY, "[=======]", Ramp.rope + 1)
        text(seatCenter - 3, seatY + 1, "'-----'", Ramp.rope + 2)
    }
}

// MARK: - Rendering

// Draws only the characters, on a transparent background.
// MARK: - Block characters

// Bytes from 128 up are not font glyphs. GlyphView draws them as filled shapes,
// so solid blocks tile with no gaps between rows and shades blend with the sky.
enum Block {
    static let full: UInt8 = 128      // solid cell
    static let dark: UInt8 = 129      // 75% ink
    static let mid: UInt8 = 130       // 50% ink
    static let light: UInt8 = 131     // 25% ink
    static let top: UInt8 = 132       // upper half
    static let bottom: UInt8 = 133    // lower half
    static let left: UInt8 = 134      // left half
    static let right: UInt8 = 135     // right half
    static let square: UInt8 = 136    // small centered square
    static let dot: UInt8 = 137       // round dot
    static let diamond: UInt8 = 138   // diamond

    // Lets art strings use the real characters.
    static func byte(for c: Character) -> UInt8 {
        switch c {
        case "\u{2588}": return full
        case "\u{2593}": return dark
        case "\u{2592}": return mid
        case "\u{2591}": return light
        case "\u{2580}": return top
        case "\u{2584}": return bottom
        case "\u{258C}": return left
        case "\u{2590}": return right
        case "\u{25A0}": return square
        case "\u{25CF}": return dot
        case "\u{25C6}": return diamond
        default: return c.asciiValue ?? 32
        }
    }
}

// MARK: - Christmas

enum TreeLights: String, CaseIterable {
    case multicolor = "Multicolor"
    case warm = "Warm White"
    case cool = "Cool White"
    case red = "Red"
    case green = "Green"
    case blue = "Blue"
    case gold = "Gold"
    case rainbow = "Rainbow Chase"
}

// Two layers that never touch: the scenery (ground, house, tree, elves, sky objects,
// fireworks) and the snow. Each frame the scene is drawn into its own buffers, the
// snow into its own, and only then are they merged: big flakes pass in front of
// everything, small flakes only fall in the empty sky behind.
final class Christmas: Canvas {
    private enum Ink {
        static let snow = palette.count
        static let shade = snow + 1
        static let deep = snow + 2
        static let ice = snow + 3
        static let treeDark = snow + 4
        static let treeMid = snow + 5
        static let treeLight = snow + 6
        static let trunk = snow + 7
        static let brick = snow + 8
        static let brickDark = snow + 9
        static let wood = snow + 10
        static let woodLight = snow + 11
        static let windowLit = snow + 12
        static let windowDim = snow + 13
        static let red = snow + 14
        static let elfGreen = snow + 15
        static let skin = snow + 16
        static let gold = snow + 17
        static let goldLight = snow + 18
        static let coal = snow + 19
        static let carrot = snow + 20
        static let scarf = snow + 21
        static let smoke = snow + 22
        static let giftBlue = snow + 23
        static let giftPurple = snow + 24
        static let moon = snow + 25
        static let sun = snow + 26
        static let forestDark = snow + 27
        static let forestMid = snow + 28
        static let hillFar = snow + 29
        static let hillNear = snow + 30
        static let lamp = snow + 31
        static let wire = snow + 32
        static let boot = snow + 33
        static let fw = snow + 34       // 8 bright firework colors, then 8 dim ones
        static let bulb = snow + 50     // 8 lit bulb colors, then 8 dim ones
    }

    private static let fireHex: [Int] = [0xFF4D6D, 0xFFD60A, 0x4CC9F0, 0x80ED99,
                                         0xC77DFF, 0xFF9F1C, 0xF8F7FF, 0xFF70A6]
    private static let bulbHex: [Int] = [0xE63946, 0xFF8A1F, 0xFFD24A, 0x4ADE80,
                                         0x4CA3FF, 0xB565FF, 0xFFE4B0, 0xD8EEFF]

    private static func scaled(_ hex: Int, _ k: Double) -> CGColor {
        let r = Double((hex >> 16) & 255) / 255.0 * k
        let g = Double((hex >> 8) & 255) / 255.0 * k
        let b = Double(hex & 255) / 255.0 * k
        return CGColor(srgbRed: CGFloat(r), green: CGFloat(g), blue: CGFloat(b), alpha: 1)
    }

    private static func makeInks() -> [CGColor] {
        let fixed: [Int] = [
            0xF4F8FF, 0xC5D6EC, 0x8FA8CC, 0x9FD8FF,          // snow, shade, deep, ice
            0x0E4F2A, 0x17803F, 0x38B55A, 0x6B4423,          // trees, trunk
            0xA8452F, 0x7C3023, 0x7A5230, 0xA8794A,          // brick, mortar, wood, light wood
            0xFFD27A, 0xFFAE55,                              // window lit, dim
            0xE63946, 0x2FA84F, 0xF4C9A1,                    // red, elf green, skin
            0xFFD24A, 0xFFF3B0, 0x20242E, 0xFF8A1F, 0x3A7BD5, // gold, gold light, coal, carrot, scarf
            0x9AA3B5, 0x3A86FF, 0x9B5DE5,                    // smoke, gift blue, gift purple
            0xF6F1D3, 0xFFE9A6,                              // moon, sun
            0x0B3B24, 0x14532F, 0x2C3C6A, 0x52689A,          // forest, hills
            0xFFC96B, 0x59606E, 0x5A2A20                     // lamp, wire, boots
        ]
        var list: [CGColor] = fixed.map { rgb($0) }
        for hex in fireHex { list.append(scaled(hex, 1.0)) }
        for hex in fireHex { list.append(scaled(hex, 0.45)) }
        for hex in bulbHex { list.append(scaled(hex, 1.0)) }
        for hex in bulbHex { list.append(scaled(hex, 0.32)) }
        return list
    }

    private struct Flake {
        var x: Double; var y: Double; let vy: Double; let sway: Double; let phase: Double
        let front: Bool; let glyph: UInt8; let color: Int
    }
    private struct Bulb { let x: Int; let y: Int; let phase: Double; let index: Int; let force: Bool }
    private struct Spark {
        var x: Double; var y: Double; var vx: Double; var vy: Double
        var life: Double; let maxLife: Double; let color: Int; let drag: Double
        var gravity = 5.0
    }
    private struct Rocket { var y: Double; let x: Double; let speed: Double; let targetY: Double; let color: Int; let kind: Int }
    private struct Twinkle { let x: Int; let y: Int; let phase: Double; let speed: Double; let size: Int }
    private struct Puff { var x: Double; var y: Double; var age: Double }
    private struct Glint { let index: Int; let phase: Double }
    private struct Window { let x: Int; let y: Int; let w: Int; let h: Int; let phase: Double }
    private struct Stage {
        var base = 0.0, mid = 0.0, head = 0.0, hat = 0.0
        var face = 0.0, arms = 0.0, dissolve = 0.0, walk = 0.0
    }

    private static let loopLength = 26.0

    private var theme = Theme.auto
    private(set) var mode = Theme.night
    private var lights = TreeLights.multicolor
    private var time = 0.0
    private var lastResolve = 0.0
    private var cycle = 0.0
    private var celebrated = false

    // Buffers: static scene, working scene, sky effects, back snow, front snow.
    private var baseC: [UInt8] = []
    private var baseK: [UInt8] = []
    private var sceneC: [UInt8] = []
    private var sceneK: [UInt8] = []
    private var fxC: [UInt8] = []
    private var fxK: [UInt8] = []
    private var backC: [UInt8] = []
    private var backK: [UInt8] = []
    private var frontC: [UInt8] = []
    private var frontK: [UInt8] = []
    private var blank: [UInt8] = []
    private var zeros: [UInt8] = []

    private var treeBulbs: [Bulb] = []
    private var wireBulbs: [Bulb] = []
    private var windows: [Window] = []
    private var lamps: [(x: Int, y: Int)] = []
    private var glints: [Glint] = []
    private var twinkles: [Twinkle] = []
    private var flakes: [Flake] = []
    private var rockets: [Rocket] = []
    private var sparks: [Spark] = []
    private var puffs: [Puff] = []
    private var farTops: [Int] = []

    private var fireTimer = 1.5
    private var puffTimer = 0.0
    private var sleighX = -100.0
    private var sleighTimer = 12.0
    private var dissolve = 0.0

    // Easter egg: now and then the sleigh dives behind the far trees and blows up.
    private var sleighDive = false
    private var sleighStartY = 0.0
    private var sleighCrashX = 0.0
    private var sleighCrashY = 0
    private var crashTimer: Double? = nil
    private var crashPoint = (x: 0.0, y: 0.0)
    private var blasts: [(delay: Double, x: Double, y: Double)] = []

    // Layout, filled in by plant().
    private var unit = 1
    private var gy = 0
    private var treeCx = 0
    private var treeStarY = 0
    private var chimX = 0
    private var chimY = 0
    private var doorX = 0
    private var snowmanX = 0
    private var brx = 4, bry = 2, mrx = 3, mry = 1, hrx = 3, hry = 1

    override init(cols: Int, rows: Int) {
        super.init(cols: cols, rows: rows)
        inks.append(contentsOf: Christmas.makeInks())
        plant()
    }

    override func apply(option: String, animated: Bool) {
        theme = Theme(rawValue: option) ?? .auto
        mode = theme.resolved
        lastResolve = time
        tint(mode)
    }

    override func apply(extra: String) {
        lights = TreeLights(rawValue: extra) ?? .multicolor
    }

    // Snow, hills and windows take on the light of the time of day.
    private func tint(_ m: Theme) {
        func set(_ i: Int, _ hex: Int) { inks[i] = rgb(hex) }
        switch m {
        case .day:
            set(Ink.snow, 0xF8FBFF); set(Ink.shade, 0xC9DCF0); set(Ink.deep, 0x93B0D3)
            set(Ink.hillFar, 0xA9C6E4); set(Ink.hillNear, 0xD0E2F4)
            set(Ink.windowLit, 0xF3E7C8); set(Ink.windowDim, 0xD9CBA6)
            set(Ink.forestDark, 0x1B6B43); set(Ink.forestMid, 0x2A8A55)
        case .dusk:
            set(Ink.snow, 0xF3DDE8); set(Ink.shade, 0xC4A3C2); set(Ink.deep, 0x8D78A8)
            set(Ink.hillFar, 0x6A4F7E); set(Ink.hillNear, 0xAA8CB4)
            set(Ink.windowLit, 0xFFD27A); set(Ink.windowDim, 0xFFAE55)
            set(Ink.forestDark, 0x143B3A); set(Ink.forestMid, 0x1F5A4A)
        default:
            set(Ink.snow, 0xD6E4FA); set(Ink.shade, 0x9CB2D8); set(Ink.deep, 0x5F7CB0)
            set(Ink.hillFar, 0x2C3C6A); set(Ink.hillNear, 0x52689A)
            set(Ink.windowLit, 0xFFD27A); set(Ink.windowDim, 0xFFAE55)
            set(Ink.forestDark, 0x0B3B24); set(Ink.forestMid, 0x14532F)
        }
    }

    // MARK: helpers

    private func noise(_ x: Int, _ y: Int, _ salt: Int = 0) -> Int {
        var n = x &* 374761393 &+ y &* 668265263 &+ salt &* 1442695041
        n = (n ^ (n >> 13)) &* 1274126177
        return (n ^ (n >> 16)) & 0x7fffffff
    }

    private func rnd(_ x: Int, _ y: Int, _ salt: Int = 0) -> Double {
        return Double(noise(x, y, salt) % 1000) / 1000.0
    }

    // The scene is described with fill shapes, but only plain ASCII ever reaches the
    // grid. The character is picked by what the cell is made of, like the marks
    // the other wallpapers use for leaves, grass and stone.
    private func soft(_ byte: UInt8, _ ink: Int, _ x: Int, _ y: Int) -> UInt8 {
        if byte < 128 { return byte }
        let n = noise(x, y, 77)
        func pick(_ s: String) -> UInt8 {
            let a = Array(s.utf8)
            return a[n % a.count]
        }
        let ground = y >= gy
        if byte == Block.dot {
            if ink >= Ink.bulb { return ascii("o") }
            if ink >= Ink.fw { return ascii("O") }
            if ink == Ink.coal { return ascii("o") }
            if ink == Ink.snow || ink == Ink.ice { return ascii("*") }
            return ascii("O")
        }
        if byte == Block.diamond || byte == Block.square { return ascii("*") }
        if ink == Ink.snow || ink == Ink.shade || ink == Ink.deep {
            let shaded = ink != Ink.snow
            if byte == Block.top || byte == Block.bottom {
                return ground ? ascii("_") : pick("*\"'`")
            }
            if ground { return shaded ? pick(":;.:,") : pick(".,'`.,") }
            return shaded ? pick(":~") : pick("=~-=")
        }
        if ink == Ink.ice { return ascii("v") }
        if ink == Ink.hillFar {
            if byte == Block.bottom { return ascii("~") }
            return byte == Block.dark ? ascii(".") : pick(":.:;")
        }
        if ink == Ink.hillNear { return byte == Block.bottom ? pick("^^~") : pick(".,.'") }
        if ink == Ink.forestDark || ink == Ink.forestMid { return pick("^^A^") }
        if ink == Ink.treeLight { return byte == Block.dark ? pick("'\"") : pick("*o@*") }
        if ink == Ink.treeMid { return byte == Block.dark ? pick("'\"") : pick("&8@o") }
        if ink == Ink.treeDark { return byte == Block.dark ? pick("'\"") : pick("%&8@") }
        if ink == Ink.trunk { return ascii("|") }
        if ink == Ink.brick { return ascii("#") }
        if ink == Ink.brickDark { return ascii("=") }
        if ink == Ink.wood { return pick("||H|") }
        if ink == Ink.woodLight { return ascii("=") }
        if ink == Ink.moon || ink == Ink.sun { return byte == Block.dark ? ascii("o") : pick("O@0O") }
        if ink == Ink.skin {
            if byte == Block.right { return ascii("(") }
            if byte == Block.left { return ascii(")") }
            return ascii("o")
        }
        switch byte {
        case Block.dark: return ascii("%")
        case Block.mid: return ascii(":")
        case Block.light: return ascii(".")
        case Block.top: return ascii("\"")
        case Block.bottom: return ascii("_")
        case Block.left: return ascii("[")
        case Block.right: return ascii("]")
        default: return ascii("#")
        }
    }

    // Row 0 stays empty so nothing sits under the menu bar.
    private func pb(_ x: Int, _ y: Int, _ byte: UInt8, _ color: Int) {
        guard x >= 0, x < cols, y >= 1, y < rows else { return }
        baseC[y * cols + x] = soft(byte, color, x, y)
        baseK[y * cols + x] = UInt8(color)
    }

    private func ps(_ x: Int, _ y: Int, _ byte: UInt8, _ color: Int) {
        guard x >= 0, x < cols, y >= 1, y < rows else { return }
        sceneC[y * cols + x] = soft(byte, color, x, y)
        sceneK[y * cols + x] = UInt8(color)
    }

    private func pf(_ x: Int, _ y: Int, _ byte: UInt8, _ color: Int) {
        guard x >= 0, x < cols, y >= 1, y < rows else { return }
        fxC[y * cols + x] = soft(byte, color, x, y)
        fxK[y * cols + x] = UInt8(color)
    }

    // Same as ps, but only into empty sky so it never covers scenery.
    private func psFree(_ x: Int, _ y: Int, _ byte: UInt8, _ color: Int) {
        guard x >= 0, x < cols, y >= 1, y < rows else { return }
        if baseC[y * cols + x] != 32 { return }
        sceneC[y * cols + x] = soft(byte, color, x, y)
        sceneK[y * cols + x] = UInt8(color)
    }

    private func pbText(_ x: Int, _ y: Int, _ t: String, _ color: Int) {
        var column = x
        for c in t {
            if c != " " { pb(column, y, Block.byte(for: c), color) }
            column += 1
        }
    }

    private func ascii(_ c: Character) -> UInt8 { return c.asciiValue ?? 32 }

    // MARK: static scenery

    override func plant() {
        let n = cols * rows
        blank = Array(repeating: 32, count: n)
        zeros = Array(repeating: 0, count: n)
        baseC = blank; baseK = zeros
        sceneC = blank; sceneK = zeros
        fxC = blank; fxK = zeros
        backC = blank; backK = zeros
        frontC = blank; frontK = zeros
        treeBulbs = []; wireBulbs = []; windows = []; lamps = []; glints = []
        rockets = []; sparks = []; puffs = []
        cycle = 0; celebrated = false; dissolve = 0
        fireTimer = 1.0
        sleighX = -100
        sleighDive = false
        crashTimer = nil
        blasts = []
        sleighTimer = Double.random(in: 8...18)
        flash = 0

        unit = rows >= 46 ? 2 : 1
        gy = rows - max(3, rows / 6)
        if unit == 2 {
            brx = 7; bry = 3; mrx = 5; mry = 2; hrx = 4; hry = 2
        } else {
            brx = 4; bry = 2; mrx = 3; mry = 1; hrx = 3; hry = 1
        }
        snowmanX = max(brx + 5, min(cols - brx - 6, cols * 40 / 100))

        buildHills()
        buildForest()
        buildGround()
        let house = buildHouse()
        buildFence(from: house.right + 3)
        let poleA = buildPole(cols * 30 / 100, heightFraction: 0.40)
        let poleB = buildPole(cols * 55 / 100, heightFraction: 0.47)
        let poleC = buildPole(cols * 90 / 100, heightFraction: 0.38)
        buildTree()
        buildCandyCanes()

        // One long string of lights: house eave, pole, pole, tree top, pole.
        wire(house.right + 1, house.eaveY, poleA.x - 2, poleA.y, sag: 2.0)
        wire(poleA.x + 2, poleA.y, poleB.x - 2, poleB.y, sag: 3.0)
        wire(poleB.x + 2, poleB.y, treeCx - 2, treeStarY, sag: 3.0)
        wire(treeCx + 2, treeStarY, poleC.x - 2, poleC.y, sag: 3.0)

        twinkles = []
        let starCount = max(12, n / 55)
        let skyBottom = max(3, rows * 45 / 100)
        for _ in 0..<starCount {
            twinkles.append(Twinkle(x: Int.random(in: 0..<cols), y: Int.random(in: 1..<skyBottom),
                                    phase: Double.random(in: 0..<6.28), speed: Double.random(in: 0.6...2.2),
                                    size: Int.random(in: 0..<10)))
        }
        makeFlakes()
    }

    private func buildHills() {
        farTops = Array(repeating: gy, count: cols)
        let h = Double(rows)
        for x in 0..<cols {
            let fx = Double(x)
            let wobbleA = 2.2 * sin(fx * 0.045 + 1.0)
            let wobbleB = 1.4 * sin(fx * 0.13)
            let farTop = Int((Double(gy) - 0.17 * h - wobbleA - wobbleB).rounded())
            farTops[x] = farTop
            var y = farTop
            while y < gy {
                if y == farTop {
                    pb(x, y, Block.bottom, Ink.hillFar)
                } else if noise(x, y, 4) % 7 == 0 {
                    pb(x, y, Block.dark, Ink.hillFar)
                } else {
                    pb(x, y, Block.full, Ink.hillFar)
                }
                y += 1
            }
        }
    }

    private func buildForest() {
        var x = 0
        while x < cols {
            let n = noise(x, 1, 7)
            let tall = 3 + n % 3 + (unit - 1) * 3
            pine(x, baseY: farTops[x] + 2, height: tall, dark: n % 2 == 0)
            x += 2 + n % 3
        }
        // The nearer, lower hill sits in front of the trees.
        for x in 0..<cols {
            let fx = Double(x)
            let wobbleA = 1.5 * sin(fx * 0.09 + 4.0)
            let wobbleB = sin(fx * 0.27)
            let nearTop = Int((Double(gy) - 2.0 - Double(unit) - wobbleA - wobbleB).rounded())
            var y = nearTop
            while y < gy {
                pb(x, y, y == nearTop ? Block.bottom : Block.full, Ink.hillNear)
                y += 1
            }
        }
    }

    private func pine(_ x: Int, baseY: Int, height: Int, dark: Bool) {
        let color = dark ? Ink.forestDark : Ink.forestMid
        for i in 0..<height {
            let half = i / 2 + (i > 0 ? 1 : 0) / 2
            let y = baseY - height + 1 + i
            for dx in -half...half {
                if i == 0 { pb(x, y, Block.bottom, Ink.snow) }
                else if i == 1 && dx == 0 { pb(x + dx, y, Block.top, Ink.snow) }
                else { pb(x + dx, y, Block.full, color) }
            }
        }
    }

    private func buildGround() {
        for y in gy..<rows {
            let depth = y - gy
            for x in 0..<cols {
                let r = rnd(x, y, 5)
                var color = Ink.snow
                var byte = Block.full
                if depth > 0 && r < 0.10 { color = Ink.shade }
                else if depth > 0 && r < 0.17 { byte = Block.dark; color = Ink.shade }
                else if r > 0.97 { color = Ink.shade }
                pb(x, y, byte, color)
                if r > 0.90 { glints.append(Glint(index: y * cols + x, phase: r * 60)) }
            }
        }
        // A trodden path from the front door.
        let doorCenter = max(6, min(cols * 15 / 100, cols - 7))
        for y in (gy + 1)..<rows {
            let depth = y - gy
            let center = doorCenter + depth
            let half = 1 + depth
            for x in (center - half)...(center + half) {
                pb(x, y, depth % 2 == 0 ? Block.full : Block.dark, Ink.shade)
            }
        }
    }

    // Returns where the right edge and the eave of the house ended up.
    private func buildHouse() -> (right: Int, eaveY: Int) {
        let width = max(12, min(34, cols * 22 / 100))
        let hx = max(width / 2 + 1, cols * 15 / 100)
        doorX = hx
        let x0 = hx - width / 2
        let x1 = x0 + width - 1
        let wallH = max(4, min(9, rows / 5))
        let wallTop = gy - wallH + 1

        for y in wallTop...gy {
            for x in x0...x1 {
                let mortar = y % 2 == 0 && (x + ((y / 2) % 2) * 2) % 4 == 0
                pb(x, y, mortar ? Block.dark : Block.full, mortar ? Ink.brickDark : Ink.brick)
            }
        }

        // Roof, heavy with snow.
        let roofH = max(3, width / 4)
        for i in 0..<roofH {
            let y = wallTop - 1 - i
            let span = width / 2 + 1
            let half = span - (i * span) / roofH
            for x in (hx - half)...(hx + half) {
                let dim = (x + y) % 3 == 0
                if i == 0 { pb(x, y, Block.full, Ink.shade) }
                else { pb(x, y, dim ? Block.dark : Block.full, dim ? Ink.shade : Ink.snow) }
            }
        }

        // Chimney, found by where the roof is at that column.
        let cx = hx + width / 4
        var roofIndex = 0
        for i in 0..<roofH {
            let span = width / 2 + 1
            let half = span - (i * span) / roofH
            if abs(cx - hx) <= half { roofIndex = i }
        }
        let roofTop = wallTop - 1 - roofIndex
        let chimneyH = 3 + unit
        for y in (roofTop - chimneyH)...roofTop {
            pb(cx, y, Block.full, Ink.brick)
            pb(cx + 1, y, Block.full, Ink.brickDark)
        }
        pb(cx, roofTop - chimneyH - 1, Block.top, Ink.snow)
        pb(cx + 1, roofTop - chimneyH - 1, Block.top, Ink.snow)
        chimX = cx
        chimY = roofTop - chimneyH - 2

        // Icicles along the gutter; the bulbs share this row.
        var bulbIndex = 0
        for x in x0...x1 {
            if x % 2 == 0 {
                wireBulbs.append(Bulb(x: x, y: wallTop, phase: Double(x) * 0.7, index: bulbIndex, force: true))
                bulbIndex += 1
            } else if noise(x, 2, 9) % 3 != 0 {
                pb(x, wallTop, Block.top, Ink.ice)
            }
        }

        // Front door with a wreath.
        let doorW = unit == 2 ? 4 : 3
        let doorH = min(wallH - 1, 2 + unit)
        let dx0 = hx - doorW / 2
        for y in (gy - doorH + 1)...gy {
            for x in dx0..<(dx0 + doorW) { pb(x, y, Block.full, Ink.wood) }
        }
        pb(dx0 + doorW - 1, gy - doorH / 2, Block.dot, Ink.gold)
        pb(hx, gy - doorH + 1, Block.dot, Ink.treeLight)
        pb(hx, gy - doorH + 1 + (unit == 2 ? 1 : 0), Block.diamond, Ink.red)
        for x in (dx0 - 1)...(dx0 + doorW) { pb(x, gy + 1, Block.full, Ink.shade) }

        // Two warm windows.
        let ww = unit == 2 ? 4 : 3
        let wh = unit == 2 ? 3 : 2
        let wy = wallTop + 2
        for wx in [x0 + 2, x1 - 1 - ww] {
            pb(wx - 1, wy, Block.full, Ink.wood); pb(wx + ww, wy, Block.full, Ink.wood)
            pb(wx - 1, wy + 1, Block.full, Ink.wood); pb(wx + ww, wy + 1, Block.full, Ink.wood)
            for x in (wx - 1)...(wx + ww) { pb(x, wy + wh, Block.top, Ink.snow) }
            windows.append(Window(x: wx, y: wy, w: ww, h: wh, phase: Double(wx) * 0.9))
        }
        return (right: x1, eaveY: wallTop)
    }

    private func buildFence(from startX: Int) {
        let endX = cols * 30 / 100 - 4
        guard endX > startX + 3 else { return }
        for x in startX...endX {
            pb(x, gy - 1, Block.top, Ink.woodLight)
        }
        var x = startX
        while x <= endX {
            pb(x, gy, Block.full, Ink.wood)
            pb(x, gy - 1, Block.full, Ink.wood)
            pb(x, gy - 2, Block.top, Ink.snow)
            x += 4
        }
    }

    private func buildPole(_ x: Int, heightFraction: Double) -> (x: Int, y: Int) {
        let height = max(6, Int(Double(rows) * heightFraction))
        let topY = max(3, gy - height)
        for y in topY...gy { pb(x, y, Block.full, Ink.wood) }
        for dx in -2...2 { pb(x + dx, topY + 1, Block.full, Ink.woodLight) }
        pb(x, topY - 1, ascii("O"), Ink.lamp)
        lamps.append((x: x, y: topY - 1))
        pb(x - 1, gy, Block.full, Ink.snow); pb(x + 1, gy, Block.full, Ink.snow)
        pb(x, topY, Block.top, Ink.snow)
        return (x: x, y: topY + 1)
    }

    // A hanging strand with a bulb every few columns.
    private func wire(_ ax: Int, _ ay: Int, _ bx: Int, _ by: Int, sag: Double) {
        guard bx > ax else { return }
        let span = Double(bx - ax)
        var lastY = ay
        var count = wireBulbs.count
        for x in ax...bx {
            let t = Double(x - ax) / span
            let line = Double(ay) + Double(by - ay) * t
            let drop = sag * 4.0 * t * (1.0 - t)
            let y = Int((line + drop).rounded())
            var glyph = ascii("-")
            if y < lastY { glyph = ascii("/") } else if y > lastY { glyph = ascii("\\") }
            pb(x, y, glyph, Ink.wire)
            if (x - ax) % 3 == 1 {
                wireBulbs.append(Bulb(x: x, y: y + 1, phase: Double(count) * 1.3, index: count, force: false))
                count += 1
            }
            lastY = y
        }
    }

    private func buildTree() {
        let treeH = max(9, Int(Double(rows) * 0.60))
        treeCx = max(8, min(cols - 9, cols * 66 / 100))
        let trunkH = max(2, treeH / 9)
        let bottom = gy - trunkH
        let fRows = max(5, treeH - trunkH - 1)
        let top = bottom - fRows + 1
        treeStarY = max(2, top - 1)
        let tiers = fRows >= 26 ? 5 : (fRows >= 14 ? 4 : 3)
        let tierLen = max(4, Int((Double(fRows) * 1.6 / Double(tiers)).rounded(.up)))
        let widest = max(4, min(Int(Double(fRows) * 0.9), min(treeCx - 1, cols - 2 - treeCx)))

        for y in (bottom + 1)...gy {
            for dx in -1...1 { pb(treeCx + dx, y, Block.full, Ink.trunk) }
        }
        pb(treeCx - 2, gy, Block.full, Ink.snow); pb(treeCx + 2, gy, Block.full, Ink.snow)

        var bulbIndex = 0
        for t in 0..<tiers {
            let tierTop = top + (t * (fRows - tierLen)) / max(1, tiers - 1)
            let frac = 0.38 + 0.62 * Double(t + 1) / Double(tiers)
            let reach = max(2, Int(Double(widest) * frac))
            for r in 0..<tierLen {
                let y = tierTop + r
                let grow = Double(r + 1) / Double(tierLen)
                let half = max(0, Int((Double(reach) * grow).rounded()))
                for dx in -half...half {
                    let x = treeCx + dx
                    let side = half > 0 ? Double(dx) / Double(half) : 0.0
                    var v = 0.30 - side * 0.35 + rnd(x, y, 11) * 0.5
                    if r == tierLen - 1 { v -= 0.30 }
                    var color = Ink.treeDark
                    if v > 0.55 { color = Ink.treeLight } else if v > 0.28 { color = Ink.treeMid }
                    var byte = Block.full
                    if abs(dx) == half && r % 2 == 1 { byte = Block.dark }
                    pb(x, y, byte, color)
                }
                // Snow caught on the branch tips.
                if half > 1 {
                    if rnd(treeCx - half, y, 21) < 0.35 { pb(treeCx - half, y, Block.top, Ink.snow) }
                    if rnd(treeCx + half, y, 22) < 0.35 { pb(treeCx + half, y, Block.top, Ink.snow) }
                }
                if r == 0 { pb(treeCx, y, Block.top, Ink.snow) }
            }
            // Garlands of bulbs across the tier.
            var garlandRows = [tierLen - 2]
            if tierLen >= 8 { garlandRows.append(tierLen / 2 - 1) }
            for r in garlandRows {
                let y = tierTop + r
                let grow = Double(r + 1) / Double(tierLen)
                let half = max(0, Int((Double(reach) * grow).rounded()))
                var dx = -half + 1
                while dx <= half - 1 {
                    let x = treeCx + dx + (r % 2)
                    treeBulbs.append(Bulb(x: x, y: y, phase: Double(bulbIndex) * 0.9, index: bulbIndex, force: true))
                    bulbIndex += 1
                    dx += 3
                }
            }
        }

        // Baubles hung on the branches.
        let baubleInks = [Ink.red, Ink.gold, Ink.giftBlue, Ink.giftPurple, Ink.goldLight, Ink.red]
        var placed = 0
        let wanted = fRows * 3 / 2
        var attempt = 0
        while placed < wanted && attempt < wanted * 8 {
            attempt += 1
            let y = top + 2 + noise(attempt, 3, 31) % max(1, fRows - 3)
            let x = treeCx - widest + noise(attempt, 4, 32) % (2 * widest + 1)
            guard x >= 0, x < cols, y >= 1, y < rows else { continue }
            let i = y * cols + x
            let ink = Int(baseK[i])
            if baseC[i] == Block.full && ink >= Ink.treeDark && ink <= Ink.treeLight {
                pb(x, y, Block.dot, baubleInks[placed % baubleInks.count])
                placed += 1
            }
        }

        // The star on top (its rays pulse in step()).
        pb(treeCx, treeStarY, Block.diamond, Ink.gold)

        // Presents piled around the trunk.
        let giftH = min(trunkH + 1, 2 + unit)
        let gifts: [(dx: Int, w: Int, body: Int, ribbon: Int)] = [
            (-11, 4, Ink.red, Ink.gold), (-7, 3, Ink.giftBlue, Ink.goldLight),
            (4, 4, Ink.giftPurple, Ink.gold), (9, 3, Ink.elfGreen, Ink.red),
            (13, 4, Ink.gold, Ink.red)
        ]
        for (k, g) in gifts.enumerated() {
            let gx = treeCx + g.dx
            guard gx > 0, gx + g.w < cols - 1 else { continue }
            let h = k % 2 == 0 ? giftH : max(2, giftH - 1)
            for y in (gy - h + 1)...gy {
                for x in gx..<(gx + g.w) { pb(x, y, ascii("#"), g.body) }
                pb(gx + g.w / 2, y, ascii("+"), g.ribbon)
            }
            if h >= 3 { for x in gx..<(gx + g.w) { pb(x, gy - h / 2, ascii("="), g.ribbon) } }
            pb(gx + g.w / 2, gy - h, ascii("*"), g.ribbon)
        }
    }

    private func buildCandyCanes() {
        let spots = [cols * 22 / 100, cols * 47 / 100, cols * 78 / 100]
        for x in spots {
            guard x > 1, x < cols - 2 else { continue }
            for k in 0..<3 {
                pb(x, gy - k, ascii("|"), k % 2 == 0 ? Ink.red : Ink.snow)
            }
            pb(x, gy - 3, ascii(")"), Ink.red)
        }
    }

    private func makeFlakes() {
        let area = cols * rows
        let backCount = max(24, area / 38)
        let frontCount = max(4, area / 240)
        let softGlyphs: [UInt8] = [46, 46, 44, 39, 42]
        let bigGlyphs: [UInt8] = [42, 111, 42, 43]
        flakes = []
        for _ in 0..<backCount {
            flakes.append(Flake(x: Double.random(in: 0..<Double(cols)), y: Double.random(in: 0..<Double(rows)),
                                vy: Double.random(in: 1.2...3.0), sway: Double.random(in: 0.6...1.6),
                                phase: Double.random(in: 0..<6.28), front: false,
                                glyph: softGlyphs[Int.random(in: 0..<softGlyphs.count)], color: 13))
        }
        for _ in 0..<frontCount {
            let tint = Bool.random() ? Ink.snow : Ink.ice
            flakes.append(Flake(x: Double.random(in: 0..<Double(cols)), y: Double.random(in: 0..<Double(rows)),
                                vy: Double.random(in: 3.5...6.5), sway: Double.random(in: 0.5...1.2),
                                phase: Double.random(in: 0..<6.28), front: true,
                                glyph: bigGlyphs[Int.random(in: 0..<bigGlyphs.count)], color: tint))
        }
    }

    // MARK: lights

    private func treeLightInk(_ bulb: Bulb) -> Int {
        var hue = 0
        var lit = sin(time * 2.2 + bulb.phase) > -0.55
        switch lights {
        case .multicolor: hue = [0, 2, 3, 4, 5, 1][bulb.index % 6]
        case .warm: hue = 6
        case .cool: hue = 7
        case .red: hue = 0
        case .green: hue = 3
        case .blue: hue = 4
        case .gold: hue = 2
        case .rainbow:
            hue = (bulb.index + Int(time * 3.0)) % 6
            lit = true
        }
        return Ink.bulb + hue + (lit ? 0 : 8)
    }

    // Strands on the house and poles always chase through the classic colors.
    private func strandInk(_ bulb: Bulb) -> Int {
        let hue = [0, 2, 3, 4, 5, 1][(bulb.index + Int(time * 1.6)) % 6]
        let lit = sin(time * 2.6 + bulb.phase) > -0.4
        return Ink.bulb + hue + (lit ? 0 : 8)
    }

    private func drawLights() {
        for bulb in treeBulbs {
            ps(bulb.x, bulb.y, Block.dot, treeLightInk(bulb))
        }
        for bulb in wireBulbs {
            let ink = strandInk(bulb)
            if bulb.force { ps(bulb.x, bulb.y, Block.dot, ink) }
            else { psFree(bulb.x, bulb.y, Block.dot, ink) }
        }
        // Lamp halos on the poles.
        let flicker = 0.5 + 0.5 * sin(time * 5.0)
        for lamp in lamps {
            ps(lamp.x, lamp.y, ascii("O"), flicker > 0.2 ? Ink.goldLight : Ink.lamp)
            for (dx, dy) in [(-1, 0), (1, 0), (0, -1), (0, 1), (-2, 0), (2, 0)] {
                psFree(lamp.x + dx, lamp.y + dy, Block.light, Ink.lamp)
            }
        }
        // The star on top of the tree pulses.
        let pulse = sin(time * 3.0) > 0
        let rayInk = pulse ? Ink.goldLight : Ink.gold
        ps(treeCx, treeStarY, Block.diamond, rayInk)
        ps(treeCx - 1, treeStarY, ascii("-"), rayInk)
        ps(treeCx + 1, treeStarY, ascii("-"), rayInk)
        ps(treeCx, treeStarY - 1, ascii("|"), rayInk)
        if pulse {
            ps(treeCx - 2, treeStarY - 1, ascii("."), Ink.goldLight)
            ps(treeCx + 2, treeStarY - 1, ascii("."), Ink.goldLight)
            ps(treeCx - 3, treeStarY, ascii("*"), Ink.gold)
            ps(treeCx + 3, treeStarY, ascii("*"), Ink.gold)
        }
    }

    private func drawWindows() {
        for w in windows {
            let flicker = sin(time * 1.7 + w.phase) + sin(time * 4.3 + w.phase * 2)
            let ink = flicker > -0.7 ? Ink.windowLit : Ink.windowDim
            for y in w.y..<(w.y + w.h) {
                for x in w.x..<(w.x + w.w) { ps(x, y, Block.full, ink) }
            }
            for y in w.y..<(w.y + w.h) { ps(w.x + w.w / 2, y, ascii("|"), Ink.wood) }
        }
    }

    private func drawGlints() {
        for g in glints {
            if sin(time * 1.8 + g.phase) > 0.94 {
                ps(g.index % cols, g.index / cols, ascii("*"), Ink.ice)
            }
        }
    }

    private func drawSmoke() {
        for p in puffs {
            let x = Int(p.x.rounded())
            let y = Int(p.y.rounded())
            if p.age < 1.0 { psFree(x, y, ascii("O"), Ink.smoke) }
            else if p.age < 2.0 { psFree(x, y, ascii("o"), Ink.smoke) }
            else { psFree(x, y, ascii("."), Ink.smoke) }
        }
    }

    // MARK: sky

    private func drawSky() {
        // Stars: all of them at night, half at dusk, none by day.
        if mode != .day {
            for (i, s) in twinkles.enumerated() {
                if mode == .dusk && i % 2 == 1 { continue }
                let v = sin(time * s.speed + s.phase)
                if v < -0.6 { continue }
                let ink = v > 0.3 ? 12 : 13
                if s.size >= 8 { pf(s.x, s.y, v > 0.3 ? Block.diamond : ascii("+"), ink) }
                else if s.size >= 5 { pf(s.x, s.y, ascii("*"), ink) }
                else if s.size >= 2 { pf(s.x, s.y, ascii("+"), ink) }
                else { pf(s.x, s.y, ascii("."), ink) }
            }
        }
        // Sun by day, moon otherwise.
        let mx = cols * 82 / 100
        let my = max(3, rows * 17 / 100)
        let rx = unit == 2 ? 6 : 3
        let ry = unit == 2 ? 3 : 1
        let body = mode == .day ? Ink.sun : Ink.moon
        for dy in -ry...ry {
            for dx in -rx...rx {
                let nx = Double(dx) / (Double(rx) + 0.5)
                let ny = Double(dy) / (Double(ry) + 0.5)
                if nx * nx + ny * ny > 1.0 { continue }
                let crater = mode != .day && noise(dx, dy, 41) % 6 == 0
                pf(mx + dx, my + dy, crater ? Block.dark : Block.full, body)
            }
        }
        if mode == .day {
            for k in 0..<8 {
                let a = Double(k) * Double.pi / 4.0 + time * 0.2
                let x = mx + Int((cos(a) * Double(rx + 3)).rounded())
                let y = my + Int((sin(a) * Double(ry + 2)).rounded())
                pf(x, y, ascii("+"), Ink.sun)
            }
        }
        drawSleigh()
    }

    private func setupDive() {
        let cx = Int(Double(cols) * Double.random(in: 0.25...0.8))
        sleighCrashX = Double(cx)
        var ridge = 0
        for c in max(0, cx - 5)...min(cols - 1, cx + 12) { ridge = max(ridge, farTops[c]) }
        sleighCrashY = ridge + 1
        sleighStartY = Double(rows) * 0.24
    }

    // Debug menu: start a crash dive immediately.
    func debugCrash() {
        sleighDive = true
        setupDive()
        sleighX = -16
        crashTimer = nil
    }

    private func sleighProgress() -> Double {
        let span = max(1.0, sleighCrashX + 16.0)
        return min(1.0, max(0.0, (sleighX + 16.0) / span))
    }

    // The sleigh is part of the sky layer, so it only ever shows in empty cells. On
    // the dive it sinks behind the far trees and hills; once not one cell of it is
    // left in view, the crash is scheduled a few frames later.
    private func drawSleigh() {
        guard sleighX > -90 else { return }
        let art = ["    _o__,   ", "--[____]=<*>"]
        let left = Int(sleighX.rounded())
        var baseY = Int((Double(rows) * 0.24 + sin(sleighX * 0.15) * 1.5).rounded())
        var progress = 0.0
        if sleighDive {
            progress = sleighProgress()
            let eased = progress * progress
            baseY = Int((sleighStartY + (Double(sleighCrashY) - sleighStartY) * eased).rounded())
        }
        var shown = 0
        for (row, line) in art.enumerated() {
            var i = 0
            for c in line {
                if c != " " {
                    var ink = Ink.red
                    if i >= 9 { ink = Ink.woodLight } else if c == "o" { ink = Ink.skin }
                    if c == "*" { ink = Ink.red }
                    let x = left + i
                    let y = baseY + row
                    if x >= 0, x < cols, y >= 1, y < rows, baseC[y * cols + x] == 32 { shown += 1 }
                    pf(x, y, ascii(c), ink)
                }
                i += 1
            }
        }
        for k in 1...4 {
            let x = left - k
            if noise(x, Int(time * 6), 5) % 2 == 0 {
                pf(x, baseY + 1, ascii(k < 3 ? "*" : "."), k < 3 ? Ink.goldLight : Ink.gold)
            }
        }
        if sleighDive && progress >= 1.0 && (shown == 0 || sleighX > sleighCrashX + 14.0) {
            sleighX = -100
            crashTimer = 0.2
            crashPoint = (x: Double(left + 6), y: Double(sleighCrashY) - 1.0)
        }
    }

    private func burst(_ x: Double, _ y: Double, count: Int, speed: ClosedRange<Double>, lift: Double,
                       life: ClosedRange<Double>, tones: [Int], drag: Double, gravity: Double = 5.0) {
        for _ in 0..<count {
            let angle = Double.random(in: 0..<(2.0 * Double.pi))
            let sp = Double.random(in: speed)
            let vx = cos(angle) * sp * 2.0
            let vy = -abs(sin(angle)) * sp * 1.3 - lift
            let span = Double.random(in: life)
            sparks.append(Spark(x: x, y: y, vx: vx, vy: vy, life: span, maxLife: span,
                                color: tones[Int.random(in: 0..<tones.count)], drag: drag, gravity: gravity))
        }
    }

    // A proper explosion: fireball, shockwave arc, a tall column of fire, heavy debris,
    // a few follow-up blasts and a big cloud of smoke. Everything scales with the
    // screen height. It is all sky layer, so it stays behind the trees and only
    // shows above them.
    private func crashExplosion(_ x: Double, _ y: Double) {
        let k = max(1.0, Double(rows) / 36.0)
        // Fireball.
        burst(x, y, count: 150, speed: 3.0...(12.0 * k), lift: 3.0 * k, life: 0.7...1.6,
              tones: [6, 1, 5, 5, 0], drag: 1.2)
        // Shockwave: a thin arc that races outward.
        for i in 0..<56 {
            let angle = Double(i) / 56.0 * 2.0 * Double.pi
            let sp = 16.0 * k
            sparks.append(Spark(x: x, y: y, vx: cos(angle) * sp * 2.0, vy: -abs(sin(angle)) * sp * 1.1 - 1.0,
                                life: 0.7, maxLife: 0.7, color: 6, drag: 1.8, gravity: 1.0))
        }
        // Column of fire straight up.
        for _ in 0..<60 {
            let life = Double.random(in: 1.0...2.2)
            sparks.append(Spark(x: x + Double.random(in: -3.0...3.0), y: y,
                                vx: Double.random(in: -5.0...5.0), vy: -Double.random(in: 10.0...(26.0 * k)),
                                life: life, maxLife: life, color: [0, 5, 1, 5][Int.random(in: 0..<4)], drag: 0.8))
        }
        // Heavy debris that arcs high and falls.
        for _ in 0..<30 {
            let life = Double.random(in: 2.0...3.2)
            sparks.append(Spark(x: x, y: y, vx: Double.random(in: -18.0...18.0) * 1.5,
                                vy: -Double.random(in: 8.0...(22.0 * k)),
                                life: life, maxLife: life, color: [0, 5][Int.random(in: 0..<2)], drag: 0.3, gravity: 7.0))
        }
        // Smoke cloud that lingers.
        for _ in 0..<44 {
            let life = Double.random(in: 3.0...5.0)
            sparks.append(Spark(x: x + Double.random(in: -6.0...6.0), y: y - Double.random(in: 0.0...3.0),
                                vx: Double.random(in: -5.0...5.0), vy: -Double.random(in: 1.0...5.0),
                                life: life, maxLife: life, color: 6, drag: 1.0, gravity: -0.8))
        }
        // Follow-up blasts around the wreck.
        for i in 1...4 {
            blasts.append((delay: 0.15 * Double(i) + Double.random(in: 0.0...0.1),
                           x: x + Double.random(in: -10.0...10.0), y: y - Double.random(in: 0.0...4.0)))
        }
        flash = max(flash, 0.55)
    }

    // MARK: elves and the snowman

    private func stage(_ t: Double) -> Stage {
        func ramp(_ lo: Double, _ hi: Double) -> Double { return min(1.0, max(0.0, (t - lo) / (hi - lo))) }
        var st = Stage()
        st.base = ramp(2.0, 6.0)
        st.mid = ramp(6.0, 9.5)
        st.head = ramp(9.5, 12.5)
        st.hat = ramp(12.5, 14.5)
        st.face = ramp(14.5, 16.0)
        st.arms = ramp(16.0, 17.5)
        st.dissolve = ramp(24.0, 25.4)
        st.walk = max(1.0 - ramp(0.0, 2.0), ramp(24.8, 26.0))
        return st
    }

    // Snowman parts are written through here so they can crumble away at the end.
    private func pm(_ x: Int, _ y: Int, _ byte: UInt8, _ color: Int) {
        if dissolve > 0 && Double(noise(x, y, 3) % 100) / 100.0 < dissolve { return }
        ps(x, y, byte, color)
    }

    private func ball(_ cx: Int, bottom: Int, rx: Int, ry: Int, p: Double) {
        guard p > 0.04 else { return }
        let rxp = max(0.8, (Double(rx) + 0.5) * p)
        let ryp = max(0.8, (Double(ry) + 0.5) * p)
        let centerY = Double(bottom) - Double(ry) * p
        let yTop = bottom - 2 * ry - 1
        for yy in yTop...bottom {
            let dy = Double(yy) - centerY
            if abs(dy) > ryp { continue }
            for xx in (cx - rx - 1)...(cx + rx + 1) {
                let dx = Double(xx - cx)
                let nx = dx / rxp
                let ny = dy / ryp
                let d2 = nx * nx + ny * ny
                if d2 > 1.0 { continue }
                let light = -nx * 0.55 - ny * 0.45
                var ink = Ink.deep
                if light > 0.05 { ink = Ink.snow } else if light > -0.45 { ink = Ink.shade }
                var byte = ascii("@")
                if ink == Ink.shade { byte = ascii("O") } else if ink == Ink.deep { byte = ascii("o") }
                if d2 > 0.8 && noise(xx, yy, 6) % 3 == 0 { byte = ascii("*") }
                pm(xx, yy, byte, ink)
            }
        }
    }

    private func drawSnowman(_ st: Stage, frame: Int) {
        let sx = snowmanX
        let floorY = gy + 1
        let midBottom = floorY - 2 * bry
        let headBottom = midBottom - 2 * mry
        let headTop = headBottom - 2 * hry
        let midTop = midBottom - 2 * mry
        let midCy = midBottom - mry
        let headCy = headBottom - hry

        // A little drift where the snow gets piled up.
        if st.base < 1.0 {
            let pile = Int(Double(brx) * (0.3 + 0.7 * min(1.0, cycle / 2.0)))
            for dx in -pile...pile { pm(sx + dx, floorY, ascii("_"), Ink.snow) }
        }
        ball(sx, bottom: floorY, rx: brx, ry: bry, p: st.base)
        ball(sx, bottom: midBottom, rx: mrx, ry: mry, p: st.mid)
        ball(sx, bottom: headBottom, rx: hrx, ry: hry, p: st.head)

        if st.face > 0 {
            for dx in -hrx...hrx { pm(sx + dx, midTop, ascii("="), Ink.scarf) }
            let flutter = frame % 2
            pm(sx + hrx - 1 + flutter, midTop + 1, ascii("|"), Ink.scarf)
            pm(sx + hrx - 1 + flutter, midTop + 2, ascii("!"), Ink.scarf)
            let eyeY = headCy - (hry >= 2 ? 1 : 0)
            pm(sx - 1, eyeY, Block.dot, Ink.coal)
            pm(sx + 1, eyeY, Block.dot, Ink.coal)
            if st.face > 0.5 {
                let noseY = eyeY + (hry >= 2 ? 1 : 0)
                if hry >= 2 { pm(sx + 1, noseY, ascii("="), Ink.carrot) }
                pm(sx + 2, noseY, ascii(">"), Ink.carrot)
            }
            if hry >= 2 {
                for dx in -1...1 { pm(sx + dx, headCy + 1, Block.dot, Ink.coal) }
            }
            pm(sx, midCy - (mry >= 2 ? 1 : 0), Block.dot, Ink.coal)
            pm(sx, midCy + 1, Block.dot, Ink.coal)
            pm(sx, floorY - bry - 1, Block.dot, Ink.coal)
        }

        if st.hat > 0 {
            let lift = Int((1.0 - st.hat) * 9.0)
            let brimY = headTop - lift
            let crown = unit == 2 ? 3 : 2
            for dx in -(hrx + 1)...(hrx + 1) { pm(sx + dx, brimY, ascii("="), Ink.coal) }
            for k in 1...crown {
                for dx in -(hrx - 1)...(hrx - 1) {
                    pm(sx + dx, brimY - k, k == 1 ? ascii("=") : ascii("#"), k == 1 ? Ink.red : Ink.coal)
                }
            }
        }

        if st.arms > 0 {
            let waving = cycle > 17.5 && frame % 4 < 2
            let ay = midCy
            pm(sx - mrx - 1, ay, ascii("\\"), Ink.wood)
            pm(sx - mrx - 2, ay - 1, ascii("\\"), Ink.wood)
            if waving {
                pm(sx + mrx + 1, ay - 1, ascii("/"), Ink.wood)
                pm(sx + mrx + 2, ay - 2, ascii("/"), Ink.wood)
                pm(sx + mrx + 3, ay - 3, ascii("*"), Ink.goldLight)
            } else {
                pm(sx + mrx + 1, ay, ascii("/"), Ink.wood)
                pm(sx + mrx + 2, ay - 1, ascii("/"), Ink.wood)
            }
        }

        // Sparkles while everybody celebrates.
        if cycle > 17.5 && cycle < 24.0 {
            for k in 0..<6 {
                let a = time * 2.0 + Double(k) * 1.05
                let x = sx + Int((cos(a) * Double(brx + 4)).rounded())
                let y = headTop + Int((sin(a * 1.3) * Double(bry + 3)).rounded()) + bry
                psFree(x, y, k % 2 == 0 ? ascii("*") : ascii("+"), k % 3 == 0 ? Ink.goldLight : Ink.ice)
            }
        }
        // Dust where the snowman falls apart.
        if st.dissolve > 0 && st.dissolve < 1.0 {
            for k in 0..<10 {
                let x = sx - brx + noise(k, frame, 12) % (2 * brx + 1)
                let y = headTop + noise(k, frame, 13) % max(1, floorY - headTop)
                psFree(x, y, ascii(k % 2 == 0 ? "*" : "."), Ink.snow)
            }
        }
    }

    private func elf(_ x: Int, _ feetY: Int, facing: Int, hat: Int, tunic: Int,
                     pose: Int, frame: Int, hop: Int, carryHat: Bool) {
        let top = feetY - 4 - hop
        ps(x, top, Block.dot, Ink.snow)
        ps(x - 1, top + 1, ascii("/"), hat)
        ps(x, top + 1, ascii("^"), hat)
        ps(x + 1, top + 1, ascii("\\"), hat)
        ps(x - 1, top + 2, Block.right, Ink.skin)
        ps(x, top + 2, Block.full, Ink.skin)
        ps(x + 1, top + 2, Block.left, Ink.skin)

        var leftArm = ascii("/")
        var rightArm = ascii("\\")
        var reach = false
        switch pose {
        case 1, 5:
            leftArm = ascii("\\"); rightArm = ascii("/")
        case 2:
            reach = frame % 2 == 0
        case 3:
            if frame % 2 == 0 { leftArm = ascii("\\"); rightArm = ascii("/") }
        default:
            break
        }
        if reach {
            if facing > 0 { rightArm = ascii("-") } else { leftArm = ascii("-") }
        }
        ps(x - 1, top + 3, leftArm, tunic)
        ps(x, top + 3, ascii("#"), tunic)
        ps(x + 1, top + 3, rightArm, tunic)
        if reach {
            ps(x + (facing > 0 ? 2 : -2), top + 3, ascii("-"), tunic)
        }
        if pose == 4 && frame % 2 == 1 {
            ps(x, top + 4, ascii("|"), Ink.boot)
        } else {
            ps(x - 1, top + 4, ascii("/"), Ink.boot)
            ps(x + 1, top + 4, ascii("\\"), Ink.boot)
        }
        if carryHat {
            for dx in -1...1 { ps(x + dx, top - 1, Block.full, Ink.coal) }
            ps(x, top - 2, Block.full, Ink.coal)
            ps(x, top - 1, Block.full, Ink.red)
        }
    }

    private func drawElves(_ st: Stage, frame: Int) {
        let feetY = gy + 1
        let leftTarget = snowmanX - brx - 4
        let rightTarget = snowmanX + brx + 4
        let leftX = leftTarget - Int((st.walk * 18.0).rounded())
        let rightX = rightTarget + Int((st.walk * 18.0).rounded())

        var leftPose = 2
        var rightPose = 2
        var hop = 0
        var carry = false
        if st.walk > 0.01 {
            leftPose = 4; rightPose = 4
        } else if cycle < 12.5 {
            rightPose = frame % 4 < 2 ? 2 : 0
        } else if cycle < 14.5 {
            rightPose = 5; carry = st.hat < 0.99
        } else if cycle < 17.5 {
            leftPose = 2; rightPose = 2
        } else if cycle < 21.0 {
            leftPose = 1; rightPose = 1; hop = frame % 2
        } else {
            leftPose = 3; rightPose = 3
        }
        elf(leftX, feetY, facing: 1, hat: Ink.red, tunic: Ink.elfGreen,
            pose: leftPose, frame: frame, hop: hop, carryHat: false)
        elf(rightX, feetY, facing: -1, hat: Ink.elfGreen, tunic: Ink.red,
            pose: rightPose, frame: frame + 1, hop: hop, carryHat: carry)
    }

    // MARK: fireworks

    private func launch(x: Double? = nil) {
        let targetTop = max(3.0, Double(rows) * 0.10)
        let targetBottom = max(targetTop + 1.0, Double(rows) * 0.38)
        let rocketX = x ?? Double.random(in: Double(cols) * 0.08...Double(cols) * 0.92)
        rockets.append(Rocket(y: Double(gy), x: min(Double(cols - 2), max(1.0, rocketX)),
                              speed: Double(rows) * Double.random(in: 0.55...0.8),
                              targetY: Double.random(in: targetTop...targetBottom),
                              color: Int.random(in: 0..<8), kind: Int.random(in: 0..<4)))
    }

    private func explode(_ x: Double, _ y: Double, _ color: Int, _ kind: Int) {
        let aspect = 1.9
        let count = kind == 3 ? 34 : 40
        let second = (color + 3) % 8
        for k in 0..<count {
            let angle = Double(k) / Double(count) * 2.0 * Double.pi
            var vx = 0.0
            var vy = 0.0
            switch kind {
            case 1:
                vx = cos(angle) * 7.0 * aspect
                vy = sin(angle) * 7.0
            case 2:
                let hx = 16.0 * pow(sin(angle), 3.0)
                let hy = 13.0 * cos(angle) - 5.0 * cos(2.0 * angle) - 2.0 * cos(3.0 * angle) - cos(4.0 * angle)
                vx = hx * 0.5
                vy = -hy * 0.3
            default:
                let speed = Double.random(in: 3.0...9.0)
                vx = cos(angle) * speed * aspect
                vy = sin(angle) * speed
            }
            let willow = kind == 3
            let life = willow ? Double.random(in: 2.4...3.4) : Double.random(in: 1.2...2.0)
            let tone = (kind == 1 && k % 2 == 0) ? second : color
            sparks.append(Spark(x: x, y: y, vx: vx, vy: vy, life: life, maxLife: life,
                                color: tone, drag: willow ? 0.5 : 1.4))
        }
        flash = max(flash, 0.10)
    }

    private func advanceFireworks(_ dt: Double) {
        fireTimer -= dt
        if fireTimer <= 0 {
            launch()
            if Int.random(in: 0..<4) == 0 { launch() }
            fireTimer = Double.random(in: 2.5...6.0)
        }
        var still: [Rocket] = []
        for var r in rockets {
            r.y -= r.speed * dt
            if r.y <= r.targetY {
                explode(r.x, r.y, r.color, r.kind)
            } else {
                still.append(r)
            }
        }
        rockets = still

        var alive: [Spark] = []
        for var s in sparks {
            s.life -= dt
            if s.life <= 0 { continue }
            let damp = exp(-s.drag * dt)
            s.vx *= damp
            s.vy = s.vy * damp + s.gravity * dt
            s.x += s.vx * dt
            s.y += s.vy * dt
            if s.y >= Double(gy) { continue }
            alive.append(s)
        }
        sparks = alive
        if dt > 0 { flash *= exp(-7.0 * dt) }
        if flash < 0.01 { flash = 0 }
    }

    private func drawFireworks() {
        for r in rockets {
            let x = Int(r.x.rounded())
            let y = Int(r.y.rounded())
            pf(x, y, ascii("|"), Ink.fw + 1)
            pf(x, y + 1, ascii("."), Ink.fw + 9)
            pf(x, y + 2, ascii("."), Ink.fw + 9)
        }
        for s in sparks {
            let age = 1.0 - s.life / s.maxLife
            var glyph = Block.dot
            if age > 0.85 { glyph = ascii(".") }
            else if age > 0.6 { glyph = ascii("+") }
            else if age > 0.3 { glyph = ascii("*") }
            pf(Int(s.x.rounded()), Int(s.y.rounded()), glyph, Ink.fw + s.color + (age > 0.55 ? 8 : 0))
        }
    }

    // MARK: snow (its own layer)

    private func advanceSnow(_ dt: Double) {
        let wind = 1.2 + 1.8 * sin(time * 0.17)
        let w = Double(cols)
        let h = Double(rows)
        for i in flakes.indices {
            var f = flakes[i]
            let drift = wind + sin(time * f.sway + f.phase) * 0.8
            f.y += f.vy * dt
            f.x += drift * dt * (f.front ? 1.6 : 1.0)
            if f.y >= h {
                f.y = Double.random(in: -2.0...0.0)
                f.x = Double.random(in: 0..<w)
            }
            if f.x < 0 { f.x += w }
            if f.x >= w { f.x -= w }
            flakes[i] = f
        }
    }

    private func drawSnow() {
        for f in flakes {
            let x = Int(f.x)
            let y = Int(f.y)
            guard x >= 0, x < cols, y >= 1, y < rows else { continue }
            let i = y * cols + x
            if f.front {
                frontC[i] = f.glyph
                frontK[i] = UInt8(f.color)
            } else {
                backC[i] = f.glyph
                backK[i] = UInt8(f.color)
            }
        }
    }

    // MARK: frame

    override func step(_ dt: Double) {
        time += dt
        cycle += dt
        if cycle >= Christmas.loopLength {
            cycle -= Christmas.loopLength
            celebrated = false
        }
        if theme == .auto && time - lastResolve > 60 {
            lastResolve = time
            let m = theme.resolved
            if m != mode { mode = m; tint(m) }
        }

        // Everyone cheers: send up a few rockets next to the finished snowman.
        if !celebrated && cycle >= 17.5 && cycle < 24.0 {
            celebrated = true
            launch(x: Double(snowmanX) - 8.0)
            launch(x: Double(snowmanX) + 8.0)
            launch(x: Double(snowmanX))
        }

        advanceFireworks(dt)
        advanceSnow(dt)

        if dt > 0 {
            puffTimer -= dt
            if puffTimer <= 0 {
                puffs.append(Puff(x: Double(chimX) + 0.5, y: Double(chimY), age: 0))
                puffTimer = 0.6
            }
            var kept: [Puff] = []
            for var p in puffs {
                p.age += dt
                p.y -= 1.6 * dt
                p.x += (0.9 + 0.5 * sin(p.age * 2.0)) * dt
                if p.age < 3.0 && p.y >= 1 { kept.append(p) }
            }
            puffs = kept

            if let left = crashTimer {
                let remaining = left - dt
                if remaining <= 0 {
                    crashTimer = nil
                    crashExplosion(crashPoint.x, crashPoint.y)
                } else {
                    crashTimer = remaining
                }
            }

            if !blasts.isEmpty {
                var waiting: [(delay: Double, x: Double, y: Double)] = []
                for var blast in blasts {
                    blast.delay -= dt
                    if blast.delay <= 0 {
                        let k = max(1.0, Double(rows) / 36.0)
                        burst(blast.x, blast.y, count: 50, speed: 3.0...11.0 * k, lift: 3.0 * k, life: 0.8...1.6,
                              tones: [0, 5, 1, 6], drag: 1.1)
                        flash = max(flash, 0.3)
                    } else {
                        waiting.append(blast)
                    }
                }
                blasts = waiting
            }

            if sleighX > -90 {
                sleighX += 9.0 * dt
                if sleighX > Double(cols + 20) { sleighX = -100 }
            } else {
                sleighTimer -= dt
                if sleighTimer <= 0 {
                    sleighX = -16
                    sleighTimer = Double.random(in: 35...60)
                    sleighDive = Int.random(in: 0..<4) == 0
                    if sleighDive { setupDive() }
                }
            }
        }
        render()
    }

    private func render() {
        let n = cols * rows
        sceneC = baseC
        sceneK = baseK
        fxC = blank; fxK = zeros
        backC = blank; backK = zeros
        frontC = blank; frontK = zeros

        let st = stage(cycle)
        dissolve = st.dissolve
        let frame = Int(time * 4.0)

        drawSky()
        drawFireworks()
        drawWindows()
        drawGlints()
        drawLights()
        drawSmoke()
        drawSnowman(st, frame: frame)
        drawElves(st, frame: frame)
        drawSnow()

        // Merge: front snow, then scenery, then sky effects, then back snow.
        var outC = blank
        var outK = zeros
        for i in 0..<n {
            if frontC[i] != 32 {
                outC[i] = frontC[i]; outK[i] = frontK[i]
            } else if sceneC[i] != 32 {
                outC[i] = sceneC[i]; outK[i] = sceneK[i]
            } else if fxC[i] != 32 {
                outC[i] = fxC[i]; outK[i] = fxK[i]
            } else if backC[i] != 32 {
                outC[i] = backC[i]; outK[i] = backK[i]
            }
        }
        chars = outC
        colors = outK
    }
}

final class GlyphView: NSView {
    var canvas: Canvas?
    var lightBackground = false
    var sceneTop: CGFloat = 0
    private let font = NSFont.monospacedSystemFont(ofSize: 13, weight: .bold) as CTFont
    private var glyphs = [CGGlyph](repeating: 0, count: 128)
    private(set) var cellW: CGFloat = 8
    private(set) var cellH: CGFloat = 15
    // Reused between frames to avoid allocating new arrays each time.
    private var batchGlyphs: [[CGGlyph]] = []
    private var batchPoints: [[CGPoint]] = []
    private var originalInks: [CGColor] = []
    // Block characters (bytes 128+) are drawn as shapes, grouped by ink.
    fileprivate var batchRects: [[CGRect]] = []      // ink * 4 + level (100, 75, 50, 25 percent)
    fileprivate var batchDots: [[CGRect]] = []
    fileprivate var batchDiamonds: [[CGRect]] = []
    private var lightInks: [CGColor] = []

    override init(frame: NSRect) {
        super.init(frame: frame)
        let codes: [UniChar] = (0..<128).map { UniChar($0) }
        CTFontGetGlyphsForCharacters(font, codes, &glyphs, 128)
        var m = glyphs[Int(UInt8(ascii: "M"))]
        cellW = CGFloat(CTFontGetAdvancesForGlyphs(font, .horizontal, &m, nil, 1))
        cellH = ceil(CTFontGetAscent(font) + CTFontGetDescent(font))
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    override func draw(_ dirtyRect: NSRect) {
        guard let canvas = canvas,
              let ctx = NSGraphicsContext.current?.cgContext else { return }

        // Batch glyphs by color: far faster than drawing one string per cell.
        let inks = canvas.inks
        if lightBackground {
            if originalInks.count != inks.count {
                originalInks = inks
                lightInks = inks.map(lightInk)
            } else {
                for i in inks.indices where originalInks[i] != inks[i] {
                    originalInks[i] = inks[i]
                    lightInks[i] = lightInk(inks[i])
                }
            }
        }
        if batchGlyphs.count != inks.count {
            batchGlyphs = Array(repeating: [], count: inks.count)
            batchPoints = Array(repeating: [], count: inks.count)
        }
        if batchDots.count != inks.count {
            batchRects = Array(repeating: [], count: inks.count * 4)
            batchDots = Array(repeating: [], count: inks.count)
            batchDiamonds = Array(repeating: [], count: inks.count)
        }
        for c in batchGlyphs.indices {
            batchGlyphs[c].removeAll(keepingCapacity: true)
            batchPoints[c].removeAll(keepingCapacity: true)
            batchDots[c].removeAll(keepingCapacity: true)
            batchDiamonds[c].removeAll(keepingCapacity: true)
        }
        for r in batchRects.indices { batchRects[r].removeAll(keepingCapacity: true) }
        let descent = CTFontGetDescent(font)
        let chars = canvas.chars
        let colors = canvas.colors

        for row in 0..<canvas.rows {
            let y = sceneTop - CGFloat(row + 1) * cellH + descent
            for col in 0..<canvas.cols {
                let i = row * canvas.cols + col
                let ch = chars[i]
                if ch == 32 { continue }
                let color = Int(colors[i])
                if ch >= 128 {
                    addBlock(ch, color, CGRect(x: CGFloat(col) * cellW, y: sceneTop - CGFloat(row + 1) * cellH,
                                               width: cellW, height: cellH))
                    continue
                }
                batchGlyphs[color].append(glyphs[Int(ch)])
                batchPoints[color].append(CGPoint(x: CGFloat(col) * cellW, y: y))
            }
        }

        let levels: [CGFloat] = [1.0, 0.75, 0.5, 0.25]
        for c in inks.indices {
            let fill = lightBackground ? lightInks[c] : inks[c]
            for level in 0..<4 where !batchRects[c * 4 + level].isEmpty {
                ctx.setFillColor(fill)
                ctx.setAlpha(levels[level])
                ctx.fill(batchRects[c * 4 + level])
            }
            ctx.setAlpha(1.0)
            if !batchDots[c].isEmpty {
                ctx.setFillColor(fill)
                for r in batchDots[c] { ctx.fillEllipse(in: r) }
            }
            if !batchDiamonds[c].isEmpty {
                ctx.setFillColor(fill)
                for r in batchDiamonds[c] {
                    ctx.beginPath()
                    ctx.move(to: CGPoint(x: r.midX, y: r.maxY))
                    ctx.addLine(to: CGPoint(x: r.maxX, y: r.midY))
                    ctx.addLine(to: CGPoint(x: r.midX, y: r.minY))
                    ctx.addLine(to: CGPoint(x: r.minX, y: r.midY))
                    ctx.closePath()
                    ctx.fillPath()
                }
            }
        }

        ctx.textMatrix = .identity
        for c in inks.indices where !batchGlyphs[c].isEmpty {
            ctx.setFillColor(lightBackground ? lightInks[c] : inks[c])
            CTFontDrawGlyphs(font, batchGlyphs[c], batchPoints[c], batchGlyphs[c].count, ctx)
        }
    }
}

extension GlyphView {
    fileprivate func addBlock(_ ch: UInt8, _ color: Int, _ r: CGRect) {
        let grow: CGFloat = 0.5
        let side = min(r.width, r.height)
        switch ch {
        case Block.full:
            batchRects[color * 4].append(r.insetBy(dx: -grow, dy: -grow))
        case Block.dark: batchRects[color * 4 + 1].append(r)
        case Block.mid: batchRects[color * 4 + 2].append(r)
        case Block.light: batchRects[color * 4 + 3].append(r)
        case Block.top:
            batchRects[color * 4].append(CGRect(x: r.minX - grow, y: r.midY, width: r.width + 2 * grow, height: r.height / 2 + grow))
        case Block.bottom:
            batchRects[color * 4].append(CGRect(x: r.minX - grow, y: r.minY - grow, width: r.width + 2 * grow, height: r.height / 2 + grow))
        case Block.left:
            batchRects[color * 4].append(CGRect(x: r.minX - grow, y: r.minY - grow, width: r.width / 2 + grow, height: r.height + 2 * grow))
        case Block.right:
            batchRects[color * 4].append(CGRect(x: r.midX, y: r.minY - grow, width: r.width / 2 + grow, height: r.height + 2 * grow))
        case Block.square:
            let s = side * 0.62
            batchRects[color * 4].append(CGRect(x: r.midX - s / 2, y: r.midY - s / 2, width: s, height: s))
        case Block.dot:
            let s = side * 0.85
            batchDots[color].append(CGRect(x: r.midX - s / 2, y: r.midY - s / 2, width: s, height: s))
        default:
            let s = side * 1.1
            batchDiamonds[color].append(CGRect(x: r.midX - s / 2, y: r.midY - s / 2, width: s, height: s))
        }
    }
}

final class BackdropView: NSView {
    let gradient = CAGradientLayer()
    override func makeBackingLayer() -> CALayer { gradient }
}

// The background is a gradient layer that only changes when the sky does,
// so it isn't redrawn with every frame of text.
final class WallpaperView: NSView {
    private(set) var wallpaper: Wallpaper
    private var option: String
    private(set) var canvas: Canvas!
    // Height of the menu bar. This strip stays one flat color with no characters,
    // so the menu bar has no detail behind it to smear.
    private let topInset: CGFloat
    private let glyphView: GlyphView
    private let backdrop = BackdropView()
    private var shownSky: Theme?
    private var shownMood = -1
    private var shownLight: Bool?
    private var appearanceObservation: NSKeyValueObservation?

    init(frame: NSRect, topInset: CGFloat, wallpaper: Wallpaper, option: String, still: Bool) {
        self.topInset = topInset
        self.wallpaper = wallpaper
        self.option = option
        glyphView = GlyphView(frame: NSRect(origin: .zero, size: frame.size))
        super.init(frame: frame)

        wantsLayer = true
        backdrop.frame = bounds
        backdrop.wantsLayer = true
        backdrop.gradient.startPoint = CGPoint(x: 0.5, y: 0)
        backdrop.gradient.endPoint = CGPoint(x: 0.5, y: 1)
        let edge = NSNumber(value: Double((bounds.height - topInset) / bounds.height))
        backdrop.gradient.locations = [0, edge, 1]
        addSubview(backdrop)

        glyphView.wantsLayer = true
        glyphView.sceneTop = bounds.height - topInset
        addSubview(glyphView)
        rebuild(still: still)
        NotificationCenter.default.addObserver(self, selector: #selector(refreshAppearance),
                                               name: .wallpaperAppearanceChanged, object: nil)
        appearanceObservation = NSApp.observe(\.effectiveAppearance, options: [.new]) { [weak self] _, _ in
            self?.refreshAppearance()
        }
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    deinit { NotificationCenter.default.removeObserver(self) }

    @objc private func refreshAppearance() {
        let light = !wallpaper.hasSky && WallpaperAppearance.selected.isLight
        guard canvas.lightBackground != light else { return }
        canvas.lightBackground = light
        glyphView.lightBackground = light
        tick(0)
    }

    func show(_ picked: Wallpaper, option: String, still: Bool) {
        wallpaper = picked
        self.option = option
        rebuild(still: still)
    }

    func apply(option: String, animated: Bool) {
        self.option = option
        canvas.apply(option: option, animated: animated)
        tick(0)
    }

    func debugTrigger() {
        (canvas as? Christmas)?.debugCrash()
    }

    func applyExtra(_ value: String) {
        canvas.apply(extra: value)
        tick(0)
    }

    func restart(still: Bool) {
        canvas.plant()
        if still { warmUp() }
        tick(0)
    }

    private func rebuild(still: Bool) {
        canvas = wallpaper.makeScene(
            cols: Int(ceil(bounds.width / glyphView.cellW)),
            rows: Int((bounds.height - topInset) / glyphView.cellH),
            aspect: Double(glyphView.cellH / glyphView.cellW))
        canvas.lightBackground = !wallpaper.hasSky && WallpaperAppearance.selected.isLight
        glyphView.lightBackground = canvas.lightBackground
        canvas.apply(option: option, animated: false)
        canvas.apply(extra: wallpaper.savedExtra)
        glyphView.canvas = canvas
        shownSky = nil
        shownMood = -1
        shownLight = nil
        if still { warmUp() }
        tick(0)
    }

    // Scenes start out nearly empty. If paused, run ahead 14 seconds first
    // so the still picture shows grown flowers and an open bloom.
    private func warmUp() {
        for _ in 0..<28 { canvas.step(0.5) }
    }

    // Lets a paused picture catch up with the current weather.
    func refreshWeather() {
        for _ in 0..<12 { canvas.step(0.5) }
        tick(0)
    }

    func tick(_ dt: Double) {
        canvas.step(dt)
        updateBackdrop()
        glyphView.needsDisplay = true
    }

    private func updateBackdrop() {
        let sky = (canvas as? Garden)?.mode ?? (canvas as? JapaneseLandscape)?.mode ?? (canvas as? Christmas)?.mode ?? .auto
        let canopy = canvas as? Canopy
        let mood = Int((canvas.gloom * 20).rounded()) * 16 + Int((canvas.flash * 10).rounded())
            + (canopy.map { $0.lightIndex + 1 } ?? 0) * 100_000
        guard sky != shownSky || mood != shownMood || canvas.lightBackground != shownLight else { return }
        shownSky = sky
        shownMood = mood
        shownLight = canvas.lightBackground
        let background = rgb(canvas.lightBackground ? 0xF7F6F2 : 0x000000)
        var colors = sky == .auto ? (top: background, bottom: background) : sky.sky
        if sky != .auto {
            // Storm light: drained of color, then pushed toward white by lightning.
            func stormy(_ c: CGColor) -> CGColor {
                let p = c.components ?? [0, 0, 0, 1]
                let l = 0.3 * p[0] + 0.59 * p[1] + 0.11 * p[2]
                let g = canvas.gloom, f = canvas.flash * 0.65
                func channel(_ v: CGFloat, _ gray: CGFloat, _ white: CGFloat) -> CGFloat {
                    let drained = v + (gray - v) * g
                    return drained + (white - drained) * f
                }
                return CGColor(srgbRed: channel(p[0], l * 0.85 + 0.02, 0.86),
                               green: channel(p[1], l * 0.88 + 0.03, 0.90),
                               blue: channel(p[2], l * 0.95 + 0.05, 1.0), alpha: 1)
            }
            colors = (top: stormy(colors.top), bottom: stormy(colors.bottom))
        }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        if let canopy = canopy {
            // Three stops: green at the bottom, blue partway up, nearly black at the top.
            let edge = Double((bounds.height - topInset) / bounds.height)
            let stops = canopy.backdropColors
            backdrop.gradient.locations = [0, NSNumber(value: edge * 0.45), NSNumber(value: edge), 1]
            backdrop.gradient.colors = [stops[0], stops[1], stops[2], stops[2]]
        } else {
            let edge = Double((bounds.height - topInset) / bounds.height)
            backdrop.gradient.locations = [0, NSNumber(value: edge), 1]
            backdrop.gradient.colors = [colors.bottom, colors.top, colors.top]
        }
        CATransaction.commit()
    }
}

// MARK: - App

private func coversScreen(_ info: [String: Any], visible: CGRect, ownPID: pid_t) -> Bool {
    guard let pid = info[kCGWindowOwnerPID as String] as? NSNumber,
          pid.int32Value != ownPID,
          let layer = info[kCGWindowLayer as String] as? NSNumber, layer.intValue == 0,
          let alpha = info[kCGWindowAlpha as String] as? NSNumber, alpha.doubleValue >= 0.99,
          let bounds = info[kCGWindowBounds as String] as? [String: Any],
          let rect = CGRect(dictionaryRepresentation: bounds as CFDictionary) else { return false }
    return rect.insetBy(dx: -2, dy: -2).contains(visible)
}

private struct ProcessUsage {
    let cpuNanoseconds: UInt64
    let footprint: UInt64
    let uptime: TimeInterval

    static func read() -> ProcessUsage? {
        var info = rusage_info_v2()
        let result = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: rusage_info_t?.self, capacity: 1) {
                proc_pid_rusage(getpid(), RUSAGE_INFO_V2, $0)
            }
        }
        guard result == 0 else { return nil }
        return ProcessUsage(cpuNanoseconds: info.ri_user_time + info.ri_system_time,
                            footprint: info.ri_phys_footprint,
                            uptime: ProcessInfo.processInfo.systemUptime)
    }

    func cpuPercent(since previous: ProcessUsage) -> Double? {
        guard uptime > previous.uptime, cpuNanoseconds >= previous.cpuNanoseconds else { return nil }
        return Double(cpuNanoseconds - previous.cpuNanoseconds) / 1_000_000_000
            / (uptime - previous.uptime) * 100
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private var loginItem: NSMenuItem!
    private var windows: [NSWindow] = []
    private var statusItem: NSStatusItem!
    #if CONTROL_PANEL
    private var controlPanel: ControlPanelBridge?
    #endif
    private var timer: Timer?
    private var coverageTimer: Timer?
    private var coveredWindows: Set<Int> = []
    private var reportedCoverageError = false
    private var userPaused = false
    private var pauseInLowPower = UserDefaults.standard.bool(forKey: "pauseInLowPower")
    private var pauseWhenCovered = UserDefaults.standard.bool(forKey: "pauseWhenCovered")
    private var pauseItem: NSMenuItem!
    private var lowPowerItem: NSMenuItem!
    private var coveredItem: NSMenuItem!
    private var wallpaperItems: [Wallpaper: NSMenuItem] = [:]
    private var weatherModeItems: [WeatherMode: NSMenuItem] = [:]
    private var weatherStatusItem: NSMenuItem!
    private var weatherItem: NSMenuItem!
    private var optionsItem: NSMenuItem!
    private var appearanceItems: [WallpaperAppearance: NSMenuItem] = [:]
    private let updater = Updater()
    private var autoUpdateItem: NSMenuItem!
    private var prereleaseItem: NSMenuItem!
    private var cpuUsageItem: NSMenuItem!
    private var debugItem: NSMenuItem!
    private var memoryUsageItem: NSMenuItem!
    private var usageTimer: Timer?
    private var previousUsage: ProcessUsage?
    private var reportedUsageError = false
    private var wallpaper = Wallpaper(
        rawValue: UserDefaults.standard.string(forKey: "wallpaper") ?? "") ?? .garden
    private let fps = 12.0

    private var pausedForPower: Bool {
        pauseInLowPower && ProcessInfo.processInfo.isLowPowerModeEnabled
    }
    private var isPaused: Bool { userPaused || pausedForPower }

    func applicationDidFinishLaunching(_ notification: Notification) {
        // After an update restarts the app, stay paused if it was paused before.
        userPaused = UserDefaults.standard.bool(forKey: "resumePaused")
        UserDefaults.standard.removeObject(forKey: "resumePaused")

        buildWindows()
        buildMenu()

        updater.willRelaunch = { [weak self] in
            UserDefaults.standard.set(self?.userPaused ?? false, forKey: "resumePaused")
        }
        updater.start()

        updatePlayback()

        NotificationCenter.default.addObserver(
            forName: Notification.Name.NSProcessInfoPowerStateDidChange,
            object: nil, queue: .main) { [weak self] _ in self?.updatePlayback() }

        NotificationCenter.default.addObserver(
            self, selector: #selector(buildWindows),
            name: NSApplication.didChangeScreenParametersNotification, object: nil)
    }

    @objc private func buildWindows() {
        windows.forEach { $0.orderOut(nil) }
        windows = NSScreen.screens.map { screen in
            let window = NSWindow(contentRect: screen.frame, styleMask: .borderless,
                                  backing: .buffered, defer: false)
            // All wallpaper colors are sRGB; avoid half-float HDR backing surfaces.
            window.colorSpace = .sRGB
            // Sits above the system wallpaper and below the desktop icons.
            window.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopWindow)))
            window.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
            window.ignoresMouseEvents = true
            window.hasShadow = false
            window.isReleasedWhenClosed = false
            window.setFrame(screen.frame, display: false)
            let view = WallpaperView(
                frame: NSRect(origin: .zero, size: screen.frame.size),
                topInset: max(0, screen.frame.maxY - screen.visibleFrame.maxY),
                wallpaper: wallpaper, option: wallpaper.savedOption, still: isPaused)
            window.contentView = view
            window.orderFront(nil)
            return window
        }
        if statusItem != nil { refreshCoverage() }
    }

    private func updatePlayback() {
        if isPaused || !pauseWhenCovered {
            coverageTimer?.invalidate()
            coverageTimer = nil
            coveredWindows.removeAll()
        } else if coverageTimer == nil {
            refreshCoverage()
            let t = Timer(timeInterval: 1, repeats: true) { [weak self] _ in self?.refreshCoverage() }
            t.tolerance = 0.1
            RunLoop.main.add(t, forMode: .common)
            coverageTimer = t
        }
        updateAnimationTimer()
        updatePauseItems()
    }

    private func updateAnimationTimer() {
        let allCovered = pauseWhenCovered && !windows.isEmpty &&
            windows.allSatisfy { coveredWindows.contains($0.windowNumber) }
        if isPaused || allCovered {
            timer?.invalidate()
            timer = nil
        } else if timer == nil {
            let t = Timer(timeInterval: 1 / fps, repeats: true) { [weak self] _ in self?.tick() }
            t.tolerance = 0.02
            RunLoop.main.add(t, forMode: .common)
            timer = t
        }
        // Weather is only fetched while a weather wallpaper is animating.
        WeatherService.shared.setActive(wallpaper.usesWeather && timer != nil)
    }

    private func refreshCoverage() {
        guard pauseWhenCovered && !isPaused else {
            coveredWindows.removeAll()
            updateAnimationTimer()
            return
        }
        guard let infos = CGWindowListCopyWindowInfo(
            [.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]]
        else {
            if !reportedCoverageError {
                NSLog("Ascii World: unable to inspect windows for coverage")
                reportedCoverageError = true
            }
            coveredWindows.removeAll()
            updateAnimationTimer()
            return
        }
        reportedCoverageError = false
        let ownPID = ProcessInfo.processInfo.processIdentifier
        coveredWindows = Set(windows.compactMap { window in
            guard let screen = window.screen,
                  let number = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber
            else {
                NSLog("Ascii World: unable to identify a wallpaper display for coverage")
                return nil
            }
            let display = CGDisplayBounds(number.uint32Value)
            let frame = screen.frame
            let visible = screen.visibleFrame
            let area = CGRect(x: display.minX + visible.minX - frame.minX,
                              y: display.minY + frame.maxY - visible.maxY,
                              width: visible.width, height: visible.height)
            return infos.contains { coversScreen($0, visible: area, ownPID: ownPID) }
                ? window.windowNumber : nil
        })
        updateAnimationTimer()
    }

    private func updatePauseItems() {
        guard pauseItem != nil else { return }
        if pausedForPower {
            pauseItem.title = "Paused for Low Power Mode"
        } else {
            pauseItem.title = userPaused ? "Resume" : "Pause"
        }
        pauseItem.isEnabled = !pausedForPower
        lowPowerItem.state = pauseInLowPower ? .on : .off
        coveredItem.state = pauseWhenCovered ? .on : .off
    }

    private func tick() {
        // Skip hidden desktops (covered by windows, display asleep) to save power.
        for window in windows where !coveredWindows.contains(window.windowNumber) &&
            window.occlusionState.contains(.visible) {
            (window.contentView as? WallpaperView)?.tick(1 / fps)
        }
    }

    private func isStill(_ window: NSWindow) -> Bool {
        isPaused || coveredWindows.contains(window.windowNumber)
    }

    private func buildMenu() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem.button?.title = "✿"
        let menu = NSMenu()
        menu.autoenablesItems = false

        func add(_ title: String, _ action: Selector, _ key: String = "") -> NSMenuItem {
            let item = NSMenuItem(title: title, action: action, keyEquivalent: key)
            item.target = self
            menu.addItem(item)
            return item
        }

        for w in Wallpaper.allCases {
            let item = add(w.rawValue, #selector(pickWallpaper(_:)))
            item.state = w == wallpaper ? .on : .off
            wallpaperItems[w] = item
        }
        menu.addItem(.separator())

        optionsItem = NSMenuItem(title: "Wallpaper Options", action: nil, keyEquivalent: "")
        optionsItem.submenu = NSMenu()
        optionsItem.submenu?.autoenablesItems = false
        menu.addItem(optionsItem)
        weatherItem = NSMenuItem(title: "Weather", action: nil, keyEquivalent: "")
        let weatherMenu = NSMenu()
        weatherMenu.autoenablesItems = false
        for m in WeatherMode.allCases {
            let item = NSMenuItem(title: m.rawValue, action: #selector(pickWeatherMode(_:)), keyEquivalent: "")
            item.target = self
            weatherMenu.addItem(item)
            weatherModeItems[m] = item
            if m == .off { weatherMenu.addItem(.separator()) }
        }
        weatherMenu.addItem(.separator())
        weatherStatusItem = NSMenuItem(title: WeatherService.shared.summary, action: nil, keyEquivalent: "")
        weatherStatusItem.isEnabled = false
        weatherMenu.addItem(weatherStatusItem)
        let cityItem = NSMenuItem(title: "Set City...", action: #selector(setWeatherCity), keyEquivalent: "")
        cityItem.target = self
        weatherMenu.addItem(cityItem)
        let locationItem = NSMenuItem(title: "Use My Location", action: #selector(useMyLocation), keyEquivalent: "")
        locationItem.target = self
        weatherMenu.addItem(locationItem)
        weatherItem.submenu = weatherMenu
        updateOptionsMenu()

        let appearanceItem = NSMenuItem(title: "Appearance", action: nil, keyEquivalent: "")
        let appearanceMenu = NSMenu()
        appearanceMenu.autoenablesItems = false
        for appearance in WallpaperAppearance.allCases {
            let item = NSMenuItem(title: appearance.rawValue, action: #selector(pickAppearance(_:)), keyEquivalent: "")
            item.target = self
            item.state = appearance == WallpaperAppearance.selected ? .on : .off
            appearanceMenu.addItem(item)
            appearanceItems[appearance] = item
        }
        appearanceItem.submenu = appearanceMenu
        menu.addItem(appearanceItem)
        menu.addItem(.separator())

        pauseItem = add("Pause", #selector(togglePause), "p")
        _ = add("Restart Animation", #selector(regrow), "r")
        lowPowerItem = add("Pause in Low Power Mode", #selector(toggleLowPower))
        coveredItem = add("Pause When Covered", #selector(toggleCovered))
        updatePauseItems()
        menu.addItem(.separator())
        loginItem = add("Start at Login", #selector(toggleLogin))
        menu.delegate = self
        updateLoginItem()
        menu.addItem(.separator())
        autoUpdateItem = add("Update Automatically", #selector(toggleAutoUpdate))
        autoUpdateItem.state = updater.isAutomatic ? .on : .off
        prereleaseItem = add("Include Prerelease Updates", #selector(togglePrereleases))
        prereleaseItem.state = updater.includePrereleases ? .on : .off
        _ = add("Check for Updates...", #selector(checkForUpdates))
        cpuUsageItem = NSMenuItem(title: "CPU: Measuring...", action: nil, keyEquivalent: "")
        cpuUsageItem.isEnabled = false
        menu.addItem(cpuUsageItem)
        memoryUsageItem = NSMenuItem(title: "Memory: Measuring...", action: nil, keyEquivalent: "")
        memoryUsageItem.isEnabled = false
        menu.addItem(memoryUsageItem)
        debugItem = add("Debug: Sleigh Crash", #selector(debugSleigh))
        updateUsageVisibility()
        let versionItem = NSMenuItem(title: "Version \(Updater.currentVersion)",
                                     action: nil, keyEquivalent: "")
        versionItem.isEnabled = false
        menu.addItem(versionItem)
        menu.addItem(.separator())
        _ = add("Quit Ascii World", #selector(quit), "q")
        #if CONTROL_PANEL
        controlPanel = ControlPanelBridge(menu: menu, wallpaperItems: wallpaperItems)
        #endif
        statusItem.menu = menu
    }

    // The setting can also be changed in System Settings, so re-read it each time.
    func menuNeedsUpdate(_ menu: NSMenu) {
        updateLoginItem()
        updateWeatherMenu()
        prereleaseItem.isEnabled = !updater.isBusy
        prereleaseItem.state = updater.includePrereleases ? .on : .off
        updateUsageVisibility()
    }

    func menuWillOpen(_ menu: NSMenu) {
        guard updater.includePrereleases else { return }
        previousUsage = nil
        refreshUsage()
        let timer = Timer(timeInterval: 1, repeats: true) { [weak self] _ in self?.refreshUsage() }
        timer.tolerance = 0.1
        RunLoop.main.add(timer, forMode: .eventTracking)
        usageTimer = timer
    }

    func menuDidClose(_ menu: NSMenu) {
        usageTimer?.invalidate()
        usageTimer = nil
        previousUsage = nil
    }

    private func updateUsageVisibility() {
        cpuUsageItem.isHidden = !updater.includePrereleases
        memoryUsageItem.isHidden = !updater.includePrereleases
        debugItem.isHidden = !updater.includePrereleases
        debugItem.isEnabled = wallpaper == .christmas
    }

    // Prerelease-only: sends the Christmas sleigh into the trees right away.
    @objc private func debugSleigh() {
        for window in windows {
            (window.contentView as? WallpaperView)?.debugTrigger()
        }
    }

    private func refreshUsage() {
        guard let usage = ProcessUsage.read() else {
            if !reportedUsageError {
                NSLog("Ascii World: unable to read process usage: %s", strerror(errno))
                reportedUsageError = true
            }
            cpuUsageItem.title = "CPU: Unavailable"
            memoryUsageItem.title = "Memory: Unavailable"
            previousUsage = nil
            return
        }
        reportedUsageError = false
        if let previous = previousUsage, let percent = usage.cpuPercent(since: previous) {
            cpuUsageItem.title = String(format: "CPU: %.1f%%", percent)
        } else {
            cpuUsageItem.title = "CPU: Measuring..."
        }
        memoryUsageItem.title = String(format: "Memory: %.1f MB", Double(usage.footprint) / 1_000_000)
        previousUsage = usage
    }

    private func updateLoginItem() {
        switch SMAppService.mainApp.status {
        case .enabled:
            loginItem.state = .on
            loginItem.title = "Start at Login"
        case .requiresApproval:
            loginItem.state = .mixed
            loginItem.title = "Start at Login (needs approval)"
        default:
            loginItem.state = .off
            loginItem.title = "Start at Login"
        }
    }

    @objc private func toggleLogin() {
        let service = SMAppService.mainApp
        do {
            switch service.status {
            case .enabled:
                try service.unregister()
            case .requiresApproval:
                SMAppService.openSystemSettingsLoginItems()
            default:
                // A copy running from the disk image would be gone after a restart.
                let path = Bundle.main.bundlePath
                if path.hasPrefix("/Volumes/") || path.contains("/AppTranslocation/") {
                    showAlert("Move Ascii World to Applications first",
                              "Drag the app into the Applications folder, open it from there, "
                              + "then turn on Start at Login.")
                    return
                }
                try service.register()
                if service.status == .requiresApproval {
                    SMAppService.openSystemSettingsLoginItems()
                }
            }
        } catch {
            showAlert("Couldn't change Start at Login", error.localizedDescription)
        }
        updateLoginItem()
    }

    private func showAlert(_ title: String, _ message: String) {
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = message
        NSApp.activate(ignoringOtherApps: true)
        alert.runModal()
    }

    @objc private func togglePause() {
        userPaused.toggle()
        updatePlayback()
    }

    @objc private func toggleLowPower() {
        pauseInLowPower.toggle()
        UserDefaults.standard.set(pauseInLowPower, forKey: "pauseInLowPower")
        updatePlayback()
    }

    @objc private func toggleCovered() {
        pauseWhenCovered.toggle()
        UserDefaults.standard.set(pauseWhenCovered, forKey: "pauseWhenCovered")
        updatePlayback()
    }

    @objc private func toggleAutoUpdate() {
        updater.isAutomatic.toggle()
        autoUpdateItem.state = updater.isAutomatic ? .on : .off
        // Turning it on checks right away.
        updater.check(userInitiated: false)
    }

    @objc private func togglePrereleases() {
        guard !updater.isBusy else {
            showAlert("Update in progress", "Wait for the current update check to finish.")
            return
        }
        updater.includePrereleases.toggle()
        prereleaseItem.state = updater.includePrereleases ? .on : .off
        updateUsageVisibility()
    }

    @objc private func checkForUpdates() {
        updater.check(userInitiated: true)
    }

    @objc private func pickAppearance(_ sender: NSMenuItem) {
        guard let appearance = WallpaperAppearance(rawValue: sender.title) else { return }
        UserDefaults.standard.set(appearance.rawValue, forKey: "wallpaperAppearance")
        for (choice, item) in appearanceItems { item.state = choice == appearance ? .on : .off }
        NotificationCenter.default.post(name: .wallpaperAppearanceChanged, object: nil)
    }

    private func updateWeatherMenu() {
        let service = WeatherService.shared
        for (m, item) in weatherModeItems { item.state = m == service.mode ? .on : .off }
        weatherStatusItem?.title = service.mode == .live ? service.summary : "Weather: showing \(service.mode.rawValue)"
    }

    // Paused pictures only change when asked, so catch them up.
    private func refreshStillWeather() {
        for window in windows where isStill(window) {
            guard let view = window.contentView as? WallpaperView, view.wallpaper.usesWeather else { continue }
            view.refreshWeather()
        }
    }

    @objc private func pickWeatherMode(_ sender: NSMenuItem) {
        guard let picked = WeatherMode(rawValue: sender.title) else { return }
        WeatherService.shared.mode = picked
        updateWeatherMenu()
        refreshStillWeather()
    }

    @objc private func setWeatherCity() {
        let alert = NSAlert()
        alert.messageText = "Set City"
        alert.informativeText = "Weather is shown for this city instead of your location. Example: Stockholm"
        let field = NSTextField(frame: NSRect(x: 0, y: 0, width: 240, height: 24))
        field.stringValue = WeatherService.shared.cityName ?? ""
        alert.accessoryView = field
        alert.addButton(withTitle: "Set")
        alert.addButton(withTitle: "Cancel")
        NSApp.activate(ignoringOtherApps: true)
        alert.window.initialFirstResponder = field
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        let query = field.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return }
        WeatherService.shared.setCity(query) { [weak self] found in
            if !found { self?.showAlert("City not found", "Try the name of a larger city nearby.") }
            self?.updateWeatherMenu()
        }
    }

    @objc private func useMyLocation() {
        WeatherService.shared.useMyLocation()
        updateWeatherMenu()
    }

    @objc private func regrow() {
        for window in windows {
            (window.contentView as? WallpaperView)?.restart(still: isStill(window))
        }
    }

    @objc private func pickWallpaper(_ sender: NSMenuItem) {
        guard let picked = Wallpaper(rawValue: sender.title) else { return }
        wallpaper = picked
        UserDefaults.standard.set(picked.rawValue, forKey: "wallpaper")
        for (w, item) in wallpaperItems {
            item.state = w == picked ? .on : .off
        }
        updateOptionsMenu()
        for window in windows {
            (window.contentView as? WallpaperView)?.show(picked, option: picked.savedOption,
                                                        still: isStill(window))
        }
        updateAnimationTimer()
    }

    @objc private func pickOption(_ sender: NSMenuItem) {
        guard let name = sender.representedObject as? String,
              let target = Wallpaper(rawValue: name), target == wallpaper else { return }
        UserDefaults.standard.set(sender.title, forKey: target.defaultsKey)
        updateOptionsMenu()
        for window in windows {
            guard let view = window.contentView as? WallpaperView, view.wallpaper == target else { continue }
            view.apply(option: sender.title, animated: !isStill(window))
        }
    }

    @objc private func pickExtra(_ sender: NSMenuItem) {
        guard let name = sender.representedObject as? String,
              let target = Wallpaper(rawValue: name), target == wallpaper else { return }
        UserDefaults.standard.set(sender.title, forKey: target.extraKey)
        updateOptionsMenu()
        for window in windows {
            guard let view = window.contentView as? WallpaperView, view.wallpaper == target else { continue }
            view.applyExtra(sender.title)
        }
    }

    private func updateOptionsMenu() {
        guard let submenu = optionsItem?.submenu else { return }
        submenu.removeAllItems()
        for option in wallpaper.options {
            let item = NSMenuItem(title: option, action: #selector(pickOption(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = wallpaper.rawValue
            item.state = option == wallpaper.savedOption ? .on : .off
            submenu.addItem(item)
        }
        if let title = wallpaper.extraTitle {
            submenu.addItem(.separator())
            let header = NSMenuItem(title: title, action: nil, keyEquivalent: "")
            header.isEnabled = false
            submenu.addItem(header)
            for option in wallpaper.extraOptions {
                let item = NSMenuItem(title: option, action: #selector(pickExtra(_:)), keyEquivalent: "")
                item.target = self
                item.representedObject = wallpaper.rawValue
                item.state = option == wallpaper.savedExtra ? .on : .off
                submenu.addItem(item)
            }
        }
        if wallpaper.usesWeather {
            submenu.addItem(.separator())
            submenu.addItem(weatherItem)
            updateWeatherMenu()
        }
    }

    @objc private func quit() { NSApp.terminate(nil) }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)   // menu bar only, no Dock icon
app.run()