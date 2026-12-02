import Foundation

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
