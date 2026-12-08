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
        }
    }

    // Only these scenes use weather, so only they ever cause a lookup.
    var usesWeather: Bool { self == .garden || self == .japaneseLandscape }

    // The first entry is the default.
    var options: [String] {
        switch self {
        case .garden: return Theme.allCases.map { $0.rawValue }
        case .bloom: return BloomColor.allCases.map { $0.rawValue }
        case .blackHole: return HoleColor.allCases.map { $0.rawValue }
        case .petalDrift: return PetalColor.allCases.map { $0.rawValue }
        case .rainstorm: return StormColor.allCases.map { $0.rawValue }
        case .japaneseLandscape: return Theme.allCases.map { $0.rawValue }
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

// MARK: - Rendering

// Draws only the characters, on a transparent background.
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
        for c in batchGlyphs.indices {
            batchGlyphs[c].removeAll(keepingCapacity: true)
            batchPoints[c].removeAll(keepingCapacity: true)
        }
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
                batchGlyphs[color].append(glyphs[Int(ch)])
                batchPoints[color].append(CGPoint(x: CGFloat(col) * cellW, y: y))
            }
        }

        ctx.textMatrix = .identity
        for c in inks.indices where !batchGlyphs[c].isEmpty {
            ctx.setFillColor(lightBackground ? lightInks[c] : inks[c])
            CTFontDrawGlyphs(font, batchGlyphs[c], batchPoints[c], batchGlyphs[c].count, ctx)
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
        let light = !wallpaper.usesWeather && WallpaperAppearance.selected.isLight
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
        canvas.lightBackground = !wallpaper.usesWeather && WallpaperAppearance.selected.isLight
        glyphView.lightBackground = canvas.lightBackground
        canvas.apply(option: option, animated: false)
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
        let sky = (canvas as? Garden)?.mode ?? (canvas as? JapaneseLandscape)?.mode ?? .auto
        let mood = Int((canvas.gloom * 20).rounded()) * 16 + Int((canvas.flash * 10).rounded())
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
        backdrop.gradient.colors = [colors.bottom, colors.top, colors.top]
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