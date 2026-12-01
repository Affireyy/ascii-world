// Ascii World: live ASCII wallpapers for macOS.
import AppKit
import CoreText
import QuartzCore
import ServiceManagement

// MARK: - Colors

func rgb(_ hex: Int, _ alpha: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: alpha)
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

    func makeScene(cols: Int, rows: Int, aspect: Double) -> Canvas {
        switch self {
        case .garden: return Garden(cols: cols, rows: rows)
        case .bloom:  return Bloom(cols: cols, rows: rows, aspect: aspect)
        case .blackHole: return BlackHole(cols: cols, rows: rows, aspect: aspect)
        case .petalDrift: return PetalDrift(cols: cols, rows: rows)
        case .rainstorm: return Rainstorm(cols: cols, rows: rows)
        case .japaneseLandscape: return JapaneseLandscape(cols: cols, rows: rows)
        }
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

    override func apply(option: String, animated: Bool) {
        theme = Theme(rawValue: option) ?? .auto
    }

    override init(cols: Int, rows: Int) {
        super.init(cols: cols, rows: rows)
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
        return breeze + 1.4 * exp(-distance * distance)
    }

    override func step(_ dt: Double) {
        time += dt
        clear()
        mode = theme.resolved
        drawSky(dt, mode)
        drawMeteor(dt, mode)
        drawBirds(dt, mode)
        drawHills()
        drawFlowers(dt)
        drawGrass()
        drawRabbit(dt)
        drawCreatures(dt, mode)
        drawBees(dt, mode)
        drawShed(dt)
    }

    private func drawSky(_ dt: Double, _ mode: Theme) {
        if mode != .day {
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
        for (i, line) in orb.enumerated() { text(cols * 4 / 5, 3 + i, line, 14) }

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
        guard mode != .night, !blooms.isEmpty else { return }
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
        guard mode != .night else { return }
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
        guard mode != .day else { return }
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

        if mode == .night {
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
        inks += Array(repeating: rgb(0x000000), count: 7)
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
    private struct Petal {
        var x, y, speed, phase: Double
        let shade: Int
    }

    private let firstInk = palette.count
    private var petals: [Petal] = []
    private var landscapeChars: [UInt8] = []
    private var landscapeColors: [UInt8] = []
    private var landscapeMask: [Bool] = []
    private var time = 0.0
    private var theme = Theme.auto
    private(set) var mode = Theme.night

    override init(cols: Int, rows: Int) {
        super.init(cols: cols, rows: rows)
        inks += [rgb(0x8393A9), rgb(0x8293A5), rgb(0xDCC8B5),
                 rgb(0xAF7C82), rgb(0xD65D89), rgb(0xFFB4CE), rgb(0x8B9F83)]
        prepareLandscape()
        plant()
    }

    override func apply(option: String, animated: Bool) {
        theme = Theme(rawValue: option) ?? .auto
    }

    override func plant() {
        time = 0
        petals = (0..<max(8, cols * rows / 260)).map { _ in
            Petal(x: .random(in: 0..<Double(cols)), y: .random(in: 0..<Double(rows)),
                  speed: .random(in: 0.5...1.4), phase: .random(in: 0...(2 * .pi)),
                  shade: .random(in: 0...1))
        }
    }

    override func step(_ dt: Double) {
        time += dt
        mode = theme.resolved
        clear()
        drawSky()
        for i in landscapeMask.indices where landscapeMask[i] {
            chars[i] = landscapeChars[i]
            colors[i] = landscapeColors[i]
        }
        drawPetals(dt)
    }

    private func prepareLandscape() {
        landscapeMask = Array(repeating: false, count: chars.count)
        drawMountains()
        drawDistantVillage()
        drawGround()
        drawPagoda(center: cols * 32 / 100, ground: rows * 83 / 100, tall: false)
        drawPagoda(center: cols * 63 / 100, ground: rows * 87 / 100, tall: true)
        drawSakura(center: cols * 14 / 100, ground: rows * 92 / 100)
        drawSakura(center: cols * 87 / 100, ground: rows * 95 / 100)
        drawForeground()
        for i in chars.indices where chars[i] != 32 { landscapeMask[i] = true }
        landscapeChars = chars
        landscapeColors = colors
    }

    private func drawSky() {
        if mode != .day {
            for i in 0..<max(8, cols * rows / 260) {
                let x = (i * 43 + 17) % cols
                let y = (i * 19 + 3) % max(1, rows / 2)
                let bright = sin(time * 0.7 + Double(i) * 2.3) > 0.7
                put(x, y, bright ? "+" : ".", bright ? 12 : 13)
            }
        }
        let orb = mode == .night ? [" .--. ", "(  _ )", " '--' "] :
                                  [" \\ | / ", "-(   )-", " / | \\ "]
        for (y, line) in orb.enumerated() {
            text(cols * 78 / 100, 2 + y, line, 14)
        }
        let clouds = ["   .--.   ", ".-(    ). ", "(__.__.__)"]
        for i in 0..<max(2, cols / 75) {
            let span = Double(cols + 14)
            let x = Int((Double(i * cols / max(2, cols / 75)) + time * (0.25 + Double(i) * 0.06))
                .truncatingRemainder(dividingBy: span)) - 12
            let y = 3 + (i * 5) % max(1, rows / 5)
            for (offset, line) in clouds.enumerated() { text(x, y + offset, line, 13) }
        }
    }

    private func drawMountains() {
        let peakX = cols * 49 / 100
        let peakY = max(6, rows * 30 / 100)
        let baseY = rows * 73 / 100
        let halfWidth = max(6, cols * 24 / 100)
        for x in max(0, peakX - halfWidth)...min(cols - 1, peakX + halfWidth) {
            let distance = abs(x - peakX)
            let y = peakY + distance * max(1, baseY - peakY) / halfWidth
            put(x, y, x < peakX ? "/" : (x == peakX ? "^" : "\\"), firstInk)
            if distance < halfWidth / 4 && y + 1 < baseY {
                put(x, y + 1, distance % 3 == 0 ? "'" : ".", 27)
            }
            if distance > halfWidth / 4 && distance % 8 == 0 && y + 2 < baseY {
                text(x - 1, y + 2, x < peakX ? "/'" : "'\\", firstInk)
            }
        }
    }

    private func drawDistantVillage() {
        guard cols >= 70 && rows >= 24 else { return }
        let ridge = rows * 77 / 100
        for x in 0..<cols {
            let y = ridge + Int((sin(Double(x) * 0.06) * 2).rounded())
            put(x, y, x % 9 == 0 ? "^" : "~", firstInk + 6)
            if x % 17 == 0 {
                text(x - 2, y - 2, " /\\ ", firstInk + 6)
                text(x - 2, y - 1, "/||\\", firstInk + 6)
            }
        }
        let house = ["   /\\   ", " _/==\\_ ", "  |::|  ", "  |__|  "]
        for center in [cols * 5 / 100, cols * 48 / 100, cols * 94 / 100] {
            let base = rows * 88 / 100
            for (row, line) in house.enumerated() {
                text(center - 4, base - house.count + row, line,
                     row == 2 ? 14 : firstInk + 1)
            }
        }
    }

    private func drawGround() {
        let horizon = rows * 91 / 100
        for x in 0..<cols {
            let y = min(rows - 1, horizon + Int(sin(Double(x) * 0.07)))
            put(x, y, x % 5 == 0 ? "w" : "_", firstInk + 6)
            if x % 13 < 5 && y + 2 < rows {
                put(x, y + 2, "~", 4)
            }
        }
    }

    private func drawPagoda(center: Int, ground: Int, tall: Bool) {
        let floors = max(2, min(tall ? 5 : 3, (ground - 3) / 4))
        let initialHalfWidth = max(3, min(tall ? 7 : 5, cols / 18))
        let top = ground - floors * 4
        text(center - 2, top - 2, " _|_ ", firstInk + 1)
        put(center, top - 3, "|", firstInk + 1)
        for floor in 0..<floors {
            let half = initialHalfWidth + floor
            let y = top + floor * 4
            // Erase distant outlines behind the open parts of the building.
            for row in max(0, y)...min(rows - 1, y + 3) {
                for x in max(0, center - half - 2)...min(cols - 1, center + half + 2) {
                    chars[row * cols + x] = 32
                    landscapeMask[row * cols + x] = true
                }
            }
            put(center - half, y, "/", firstInk + 1)
            put(center + half, y, "\\", firstInk + 1)
            for x in (center - half + 1)..<(center + half) {
                put(x, y, "_", firstInk + 1)
            }
            put(center - half - 2, y + 1, "\\", firstInk + 1)
            put(center + half + 2, y + 1, "/", firstInk + 1)
            for x in (center - half - 1)...(center + half + 1) {
                put(x, y + 1, (x - center).isMultiple(of: 3) ? "+" : "=", firstInk + 1)
            }
            put(center - half + 1, y + 2, "|", firstInk + 3)
            put(center + half - 1, y + 2, "|", firstInk + 3)
            for x in (center - half + 2)..<(center + half - 1) {
                let relative = x - (center - half + 2)
                put(x, y + 2, relative % 4 == 0 ? "|" : ":", relative % 4 == 0 ? firstInk + 3 : 14)
                put(x, y + 3, "_", firstInk + 2)
            }
            put(center - half + 1, y + 3, "|", firstInk + 3)
            put(center + half - 1, y + 3, "|", firstInk + 3)
            if cols >= 90 && floor < floors - 1 {
                put(center - half - 1, y + 2, "o", 1)
                put(center + half + 1, y + 2, "o", 1)
            }
        }
        let half = initialHalfWidth + floors - 1
        let base = max(ground, rows * 91 / 100)
        for y in ground..<base {
            put(center - half + 1, y, "|", firstInk + 3)
            put(center + half - 1, y, "|", firstInk + 3)
            if y == ground {
                for x in (center - half + 2)..<(center + half - 1) {
                    put(x, y, "_", firstInk + 2)
                }
            }
        }
        for x in (center - half)...(center + half) {
            put(x, base, "=", firstInk + 2)
        }
    }

    private func drawSakura(center: Int, ground: Int) {
        let height = max(5, min(12, rows / 3))
        let crown = ground - height
        for y in crown...ground {
            put(center, y, "|", firstInk + 3)
            if y > crown + height / 2 { put(center + 1, y, "|", firstInk + 3) }
        }
        for i in 1...max(2, height / 2) {
            put(center - i, crown + height / 2 - i / 2, "/", firstInk + 3)
            put(center + i, crown + height / 2 - i / 2, "\\", firstInk + 3)
        }
        let radiusX = max(4, min(12, cols / 12))
        let radiusY = max(2, min(4, rows / 10))
        for cluster in -1...1 {
            let cx = center + cluster * radiusX / 2
            let cy = crown + abs(cluster)
            for dy in -radiusY...radiusY {
                for dx in -radiusX...radiusX {
                    let shape = Double(dx * dx) / Double(radiusX * radiusX) +
                                Double(dy * dy) / Double(radiusY * radiusY)
                    let hash = abs((dx + radiusX) * 31 + (dy + radiusY) * 17 + cluster * 13 + center)
                    if shape <= 1 && hash % 7 != 0 {
                        let glyph: Character = hash % 5 == 0 ? "@" : (hash % 3 == 0 ? "*" : ".")
                        put(cx + dx, cy + dy, glyph, firstInk + 4 + hash % 2)
                    }
                }
            }
        }
    }

    private func drawForeground() {
        guard cols >= 90 && rows >= 26 else { return }
        let ground = rows * 91 / 100
        let gate = [
            " \\=========/ ",
            "  |-------|  ",
            "  |  _|_  |  ",
            "  |   |   |  ",
            "  |       |  ",
            "  |       |  "
        ]
        let x = cols * 48 / 100 - 6
        for y in (ground - gate.count)..<ground {
            for col in x..<(x + 13) {
                chars[y * cols + col] = 32
                landscapeMask[y * cols + col] = true
            }
        }
        for (row, line) in gate.enumerated() {
            text(x, ground - gate.count + row, line, firstInk + 3)
        }
        text(x + 5, ground - 3, "o", 14)

        for x in stride(from: 4, to: cols - 3, by: 13) {
            if rows >= 38 && abs(x - cols * 76 / 100) < 11 { continue }
            let y = min(rows - 1, ground + 1 + (x / 13) % 2)
            text(x, y, x % 2 == 0 ? "w^w" : "\\|/", firstInk + 6)
            put(x + 1, y - 1, x % 3 == 0 ? "*" : ".", firstInk + 5)
        }
        if rows >= 38 {
            let bridge = ["  _.-'---'-._  ", "_/|_|_|_|_|_|\\_", "  ~  ~   ~  ~  "]
            for (row, line) in bridge.enumerated() {
                text(cols * 76 / 100 - 7, min(rows - 3, ground + 1) + row, line,
                     row == 2 ? 4 : firstInk + 2)
            }
        }
    }

    private func drawPetals(_ dt: Double) {
        for i in petals.indices {
            petals[i].x += (0.8 + 0.5 * sin(time * 0.4 + petals[i].phase)) * dt
            petals[i].y += petals[i].speed * dt
            if petals[i].x >= Double(cols) { petals[i].x -= Double(cols) }
            if petals[i].y >= Double(rows) { petals[i].y -= Double(rows) }
            let petal = petals[i]
            let glyph: Character = sin(time * 1.5 + petal.phase) > 0 ? "'" : ","
            put(Int(petal.x), Int(petal.y), glyph, firstInk + 4 + petal.shade)
        }
    }
}

// MARK: - Rendering

// Draws only the characters, on a transparent background.
final class GlyphView: NSView {
    var canvas: Canvas?
    var sceneTop: CGFloat = 0
    private let font = NSFont.monospacedSystemFont(ofSize: 13, weight: .bold) as CTFont
    private var glyphs = [CGGlyph](repeating: 0, count: 128)
    private(set) var cellW: CGFloat = 8
    private(set) var cellH: CGFloat = 15
    // Reused between frames to avoid allocating new arrays each time.
    private var batchGlyphs: [[CGGlyph]] = []
    private var batchPoints: [[CGPoint]] = []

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
            ctx.setFillColor(inks[c])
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
    }

    required init?(coder: NSCoder) { fatalError("not used") }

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
        canvas.apply(option: option, animated: false)
        glyphView.canvas = canvas
        shownSky = nil
        if still { warmUp() }
        tick(0)
    }

    // Scenes start out nearly empty. If paused, run ahead 14 seconds first
    // so the still picture shows grown flowers and an open bloom.
    private func warmUp() {
        for _ in 0..<28 { canvas.step(0.5) }
    }

    func tick(_ dt: Double) {
        canvas.step(dt)
        updateBackdrop()
        glyphView.needsDisplay = true
    }

    private func updateBackdrop() {
        let sky = (canvas as? Garden)?.mode ?? (canvas as? JapaneseLandscape)?.mode ?? .auto
        guard sky != shownSky else { return }
        shownSky = sky
        let black = rgb(0x000000)
        let colors = sky == .auto ? (top: black, bottom: black) : sky.sky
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

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private var loginItem: NSMenuItem!
    private var windows: [NSWindow] = []
    private var statusItem: NSStatusItem!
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
    private var optionsItem: NSMenuItem!
    private let updater = Updater()
    private var autoUpdateItem: NSMenuItem!
    private var prereleaseItem: NSMenuItem!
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
        updateOptionsMenu()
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
        let versionItem = NSMenuItem(title: "Version \(Updater.currentVersion)",
                                     action: nil, keyEquivalent: "")
        versionItem.isEnabled = false
        menu.addItem(versionItem)
        menu.addItem(.separator())
        _ = add("Quit Ascii World", #selector(quit), "q")
        statusItem.menu = menu
    }

    // The setting can also be changed in System Settings, so re-read it each time.
    func menuNeedsUpdate(_ menu: NSMenu) {
        updateLoginItem()
        prereleaseItem.isEnabled = !updater.isBusy
        prereleaseItem.state = updater.includePrereleases ? .on : .off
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
    }

    @objc private func checkForUpdates() {
        updater.check(userInitiated: true)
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
    }

    @objc private func quit() { NSApp.terminate(nil) }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)   // menu bar only, no Dock icon
app.run()