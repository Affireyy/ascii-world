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

private extension AppDelegate {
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
print("Coverage, playback timer and canvas checks passed")
