import AppKit
import SwiftUI
import Combine

final class ControlPanelBridge: NSObject, ObservableObject, NSWindowDelegate {
    let menu: NSMenu
    let wallpaperItems: [Wallpaper: NSMenuItem]
    private var window: NSWindow?
    private let visibilityKey = "hiddenMenuWallpapers"
    private let openItem: NSMenuItem
    @Published var preview: Wallpaper = .garden
    @Published private(set) var previewDirection = 1
    @Published var showingSettings = false
    @Published var windowActive = false
    @Published var hoveredControl: String?

    init(menu: NSMenu, wallpaperItems: [Wallpaper: NSMenuItem]) {
        self.menu = menu
        self.wallpaperItems = wallpaperItems
        openItem = NSMenuItem(title: "Open Ascii World...", action: #selector(open), keyEquivalent: "")
        super.init()
        openItem.target = self
        menu.insertItem(openItem, at: 0)
        menu.insertItem(.separator(), at: 1)
        refreshVisibility()
    }

    var selected: Wallpaper {
        wallpaperItems.first { $0.value.state == .on }?.key ?? .garden
    }

    func advancePreview(_ direction: Int) {
        let wallpapers = Wallpaper.allCases
        guard direction != 0, let index = wallpapers.firstIndex(of: preview), !wallpapers.isEmpty else { return }
        let next = ((index + direction) % wallpapers.count + wallpapers.count) % wallpapers.count
        previewDirection = direction > 0 ? 1 : -1
        preview = wallpapers[next]
    }

    func applyPreview() {
        perform(wallpaperItems[preview])
    }

    func item(_ action: String) -> NSMenuItem? {
        menu.items.first { $0.action.map(NSStringFromSelector) == action }
    }

    var options: [NSMenuItem] {
        (menu.item(withTitle: "Wallpaper Options")?.submenu?.items ?? []).filter {
            $0.action.map(NSStringFromSelector) == "pickOption:"
        }
    }

    private var weatherMenu: NSMenu? {
        menu.item(withTitle: "Wallpaper Options")?.submenu?.item(withTitle: "Weather")?.submenu
    }

    var weatherOptions: [NSMenuItem] {
        (weatherMenu?.items ?? []).filter { $0.action.map(NSStringFromSelector) == "pickWeatherMode:" }
    }

    var weatherStatus: String? {
        weatherMenu?.items.first { !$0.isSeparatorItem && !$0.isEnabled }?.title
    }

    func weatherAction(_ action: String) -> NSMenuItem? {
        weatherMenu?.items.first { $0.action.map(NSStringFromSelector) == action }
    }

    var appearanceOptions: [NSMenuItem] {
        menu.item(withTitle: "Appearance")?.submenu?.items ?? []
    }

    func perform(_ item: NSMenuItem?) {
        guard let item = item, item.isEnabled, let action = item.action else { return }
        if !NSApp.sendAction(action, to: item.target, from: item) {
            NSLog("Ascii World: unable to perform menu action %@", item.title)
        }
        objectWillChange.send()
    }

    func isVisible(_ wallpaper: Wallpaper) -> Bool {
        !(UserDefaults.standard.stringArray(forKey: visibilityKey) ?? []).contains(wallpaper.rawValue)
    }

    func setVisible(_ wallpaper: Wallpaper, _ visible: Bool) {
        var hidden = Set(UserDefaults.standard.stringArray(forKey: visibilityKey) ?? [])
        if visible { hidden.remove(wallpaper.rawValue) } else { hidden.insert(wallpaper.rawValue) }
        UserDefaults.standard.set(hidden.sorted(), forKey: visibilityKey)
        refreshVisibility()
        objectWillChange.send()
    }

    private func refreshVisibility() {
        for (wallpaper, item) in wallpaperItems { item.isHidden = !isVisible(wallpaper) }
    }

    @objc func open() {
        if window == nil {
            preview = selected
            showingSettings = false
            guard let screen = NSScreen.main ?? NSScreen.screens.first else {
                NSLog("Ascii World: unable to open browser without a display")
                return
            }
            let desktopSize = screen.frame.size
            let topInset = max(0, screen.frame.maxY - screen.visibleFrame.maxY)
            let panel = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1060,
                                                     height: 1060 * desktopSize.height / desktopSize.width),
                                 styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
                                 backing: .buffered, defer: false)
            panel.title = "Ascii World"
            panel.titleVisibility = .hidden
            panel.titlebarAppearsTransparent = true
            for button in [NSWindow.ButtonType.closeButton, .miniaturizeButton, .zoomButton] {
                panel.standardWindowButton(button)?.isHidden = true
            }
            panel.isMovableByWindowBackground = true
            panel.backgroundColor = .black
            panel.appearance = NSAppearance(named: .darkAqua)
            panel.contentAspectRatio = desktopSize
            panel.contentMinSize = NSSize(width: 780, height: 780 * desktopSize.height / desktopSize.width)
            panel.isReleasedWhenClosed = false
            panel.delegate = self
            panel.contentView = NSHostingView(rootView: ControlPanel(bridge: self, desktopSize: desktopSize,
                                                                     topInset: topInset))
            panel.center()
            window = panel
        }
        menu.delegate?.menuNeedsUpdate?(menu)
        objectWillChange.send()
        window?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    func windowWillClose(_ notification: Notification) {
        windowActive = false
        window?.contentView = nil
        window = nil
    }

    func close() {
        window?.performClose(nil)
    }

    func windowDidBecomeKey(_ notification: Notification) {
        windowActive = true
    }

    func windowDidResignKey(_ notification: Notification) {
        windowActive = false
        hoveredControl = nil
    }
}

private struct ControlPanel: View {
    @ObservedObject var bridge: ControlPanelBridge
    let desktopSize: CGSize
    let topInset: CGFloat
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let refresh = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .topLeading) {
                Color.black
                ZStack {
                    PreviewScene(wallpaper: bridge.preview, desktopSize: desktopSize,
                                 topInset: topInset, playing: bridge.windowActive)
                        .frame(width: geometry.size.width, height: geometry.size.height)
                        .id(bridge.preview.rawValue)
                        .transition(previewTransition)
                }
                .frame(width: geometry.size.width, height: geometry.size.height)
                .clipped()
                .accessibilityLabel("Preview: \(bridge.preview.rawValue)")

                LinearGradient(colors: [.black.opacity(0.35), .clear, .black.opacity(0.7)],
                               startPoint: .top, endPoint: .bottom)
                    .allowsHitTesting(false)
                VStack {
                    HStack {
                        Button {
                            withAnimation(motion) { bridge.showingSettings.toggle() }
                        } label: {
                            Image(systemName: bridge.showingSettings ? "xmark" : "gearshape")
                                .font(.system(size: 17, weight: .semibold))
                                .foregroundStyle(.white)
                                .frame(width: 46, height: 46)
                                .modifier(GlassSurface(shape: Circle()))
                        }
                        .buttonStyle(QuietButtonStyle(hovering: bridge.hoveredControl == "settings"))
                        .onHover { setHover("settings", $0) }
                        .accessibilityLabel(bridge.showingSettings ? "Close settings" : "Open settings")
                        .help(bridge.showingSettings ? "Close settings" : "Settings")
                        Spacer()
                        Button { bridge.close() } label: {
                            Image(systemName: "xmark")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(.white)
                                .frame(width: 36, height: 36)
                                .modifier(GlassSurface(shape: Circle()))
                        }
                        .buttonStyle(QuietButtonStyle(hovering: bridge.hoveredControl == "close"))
                        .onHover { setHover("close", $0) }
                        .accessibilityLabel("Close window")
                        .help("Close window")
                    }
                    Spacer()
                    browserControls
                }
                .padding(.horizontal, 24)
                .padding(.top, 16)
                .padding(.bottom, 14)

                if bridge.showingSettings {
                    settings
                        .frame(width: min(390, geometry.size.width - 48),
                               height: max(240, geometry.size.height - 94))
                        .modifier(GlassSurface(shape: RoundedRectangle(cornerRadius: 22)))
                        .padding(.leading, 24)
                        .padding(.top, 70)
                        .transition(.opacity.combined(with: .move(edge: .leading)))
                }
            }
            .clipped()
        }
        .ignoresSafeArea()
        .preferredColorScheme(.dark)
        .onReceive(refresh) { _ in
            guard bridge.windowActive else { return }
            bridge.menu.delegate?.menuNeedsUpdate?(bridge.menu)
            bridge.objectWillChange.send()
        }
    }

    private var motion: Animation? {
        reduceMotion ? nil : .easeInOut(duration: 0.24)
    }

    private var previewTransition: AnyTransition {
        let offset = CGFloat(bridge.previewDirection) * 32
        return .asymmetric(insertion: .offset(x: offset).combined(with: .opacity),
                           removal: .opacity)
    }

    private var browserControls: some View {
        VStack(spacing: 12) {
            VStack(spacing: 4) {
                Text(bridge.preview.rawValue)
                    .font(.system(size: 25, weight: .semibold))
                    .shadow(color: .black.opacity(0.6), radius: 8, y: 2)
                    .id(bridge.preview.rawValue)
                    .transition(.opacity)
                Text(bridge.preview == bridge.selected ? "CURRENT WALLPAPER" : "PREVIEW")
                    .font(.system(size: 10, weight: .semibold))
                    .tracking(1.5)
                    .foregroundStyle(.white.opacity(0.75))
            }
            HStack(spacing: 6) {
                ForEach(Wallpaper.allCases, id: \.rawValue) { wallpaper in
                    Circle()
                        .fill(.white.opacity(wallpaper == bridge.preview ? 0.9 : 0.3))
                        .frame(width: wallpaper == bridge.preview ? 6 : 4,
                               height: wallpaper == bridge.preview ? 6 : 4)
                }
            }
            .accessibilityHidden(true)
            HStack(spacing: 4) {
                arrow("chevron.left", label: "Previous wallpaper", direction: -1)
                Button {
                    withAnimation(motion) { bridge.applyPreview() }
                } label: {
                    Text(bridge.preview == bridge.selected ? "Applied" : "Apply")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.white.opacity(bridge.preview == bridge.selected ? 0.7 : 1))
                        .frame(width: 90, height: 38)
                        .background(.white.opacity(bridge.preview == bridge.selected ? 0.05 : 0.18), in: Capsule())
                }
                .buttonStyle(QuietButtonStyle(hovering: bridge.hoveredControl == "apply"))
                .onHover { setHover("apply", $0) }
                .disabled(bridge.preview == bridge.selected)
                arrow("chevron.right", label: "Next wallpaper", direction: 1)
            }
            .padding(5)
            .modifier(GlassSurface(shape: Capsule()))
        }
        .frame(maxWidth: .infinity)
    }

    private func arrow(_ symbol: String, label: String, direction: Int) -> some View {
        Button {
            withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.36)) {
                bridge.advancePreview(direction)
            }
        } label: {
            Image(systemName: symbol)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 38, height: 38)
                .background(.white.opacity(bridge.hoveredControl == symbol ? 0.16 : 0), in: Circle())
        }
        .buttonStyle(QuietButtonStyle(hovering: bridge.hoveredControl == symbol))
        .onHover { setHover(symbol, $0) }
        .accessibilityLabel(label)
        .help(label)
    }

    private func setHover(_ control: String, _ inside: Bool) {
        if inside { bridge.hoveredControl = control }
        else if bridge.hoveredControl == control { bridge.hoveredControl = nil }
    }

    private var settings: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Settings").font(.system(size: 22, weight: .semibold))
                    Text("Changes also appear in the menu bar.")
                        .font(.caption).foregroundStyle(.secondary)
                }
                GroupBox("Wallpaper options") {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Applied: \(bridge.selected.rawValue)").font(.headline)
                        Picker("Style", selection: Binding(
                            get: { bridge.options.first { $0.state == .on }?.title ?? "" },
                            set: { value in bridge.perform(bridge.options.first { $0.title == value }) }
                        )) {
                            ForEach(bridge.options, id: \.title) { option in Text(option.title).tag(option.title) }
                        }
                        if !bridge.weatherOptions.isEmpty {
                            Picker("Weather", selection: Binding(
                                get: { bridge.weatherOptions.first { $0.state == .on }?.title ?? "" },
                                set: { value in bridge.perform(bridge.weatherOptions.first { $0.title == value }) }
                            )) {
                                ForEach(bridge.weatherOptions, id: \.title) { option in
                                    Text(option.title).tag(option.title)
                                }
                            }
                            if let status = bridge.weatherStatus {
                                Text(status).font(.caption).foregroundStyle(.secondary)
                            }
                            HStack {
                                Button("Set City...") { bridge.perform(bridge.weatherAction("setWeatherCity")) }
                                Button("Use My Location") { bridge.perform(bridge.weatherAction("useMyLocation")) }
                            }
                        }
                        HStack {
                            actionButton("Pause / Resume", "togglePause")
                            actionButton("Restart animation", "regrow")
                        }
                    }.frame(maxWidth: .infinity, alignment: .leading).padding(10)
                }
                GroupBox("Appearance") {
                    VStack(alignment: .leading, spacing: 10) {
                        Picker("Appearance", selection: Binding(
                            get: { bridge.appearanceOptions.first { $0.state == .on }?.title ?? "" },
                            set: { value in bridge.perform(bridge.appearanceOptions.first { $0.title == value }) }
                        )) {
                            ForEach(bridge.appearanceOptions, id: \.title) { option in
                                Text(option.title).tag(option.title)
                            }
                        }
                        Text("Affects wallpapers with black backgrounds.")
                            .font(.caption).foregroundStyle(.secondary)
                    }.frame(maxWidth: .infinity, alignment: .leading).padding(10)
                }
                GroupBox("Menu bar wallpapers") {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Choose which wallpapers appear in the menu bar. All remain available in the browser.")
                            .font(.caption).foregroundStyle(.secondary)
                        ForEach(Wallpaper.allCases, id: \.rawValue) { wallpaper in
                            Toggle(wallpaper.rawValue, isOn: Binding(
                                get: { bridge.isVisible(wallpaper) },
                                set: { bridge.setVisible(wallpaper, $0) }
                            ))
                        }
                    }.frame(maxWidth: .infinity, alignment: .leading).padding(10)
                }
                GroupBox("Playback & updates") {
                    VStack(alignment: .leading, spacing: 10) {
                        menuToggle("Pause in Low Power Mode", "toggleLowPower")
                        menuToggle("Pause When Covered", "toggleCovered")
                        menuToggle("Start at Login", "toggleLogin")
                        menuToggle("Update Automatically", "toggleAutoUpdate")
                        menuToggle("Include Prerelease Updates", "togglePrereleases")
                        HStack {
                            actionButton("Check for updates", "checkForUpdates")
                            actionButton("Quit Ascii World", "quit")
                        }
                        Text("Version \(Updater.currentVersion)").font(.caption).foregroundStyle(.secondary)
                    }.frame(maxWidth: .infinity, alignment: .leading).padding(10)
                }
                Text("Previews use the saved wallpaper settings.")
                    .font(.caption).foregroundStyle(.secondary)
            }.padding(20).frame(maxWidth: .infinity, alignment: .leading)
        }
        .toggleStyle(SettingsCheckboxStyle())
    }

    private struct SettingsCheckboxStyle: ToggleStyle {
        @Environment(\.isEnabled) private var isEnabled

        func makeBody(configuration: Configuration) -> some View {
            Button {
                configuration.isOn.toggle()
            } label: {
                HStack(spacing: 10) {
                    RoundedRectangle(cornerRadius: 5)
                        .fill(configuration.isOn ? Color.white.opacity(0.9) : Color.white.opacity(0.08))
                        .overlay(RoundedRectangle(cornerRadius: 5).stroke(.white.opacity(0.4), lineWidth: 1))
                        .overlay {
                            if configuration.isOn {
                                Image(systemName: "checkmark")
                                    .font(.system(size: 11, weight: .bold))
                                    .foregroundStyle(.black)
                            }
                        }
                        .frame(width: 19, height: 19)
                    configuration.label
                    Spacer(minLength: 0)
                }
                .contentShape(Rectangle())
                .opacity(isEnabled ? 1 : 0.45)
            }
            .buttonStyle(.plain)
            .accessibilityRepresentation {
                Toggle(isOn: configuration.$isOn) { configuration.label }
                    .toggleStyle(.checkbox)
            }
        }
    }

    private func actionButton(_ title: String, _ action: String) -> some View {
        Button(title) { bridge.perform(bridge.item(action)) }
            .disabled(bridge.item(action)?.isEnabled != true)
    }

    private func menuToggle(_ title: String, _ action: String) -> some View {
        let item = bridge.item(action)
        return Toggle(title, isOn: Binding(
            get: { item?.state == .on },
            set: { value in
                if (item?.state == .on) != value { bridge.perform(item) }
            }
        )).disabled(item?.isEnabled != true)
    }
}

private struct GlassSurface<S: Shape>: ViewModifier {
    let shape: S

    @ViewBuilder func body(content: Content) -> some View {
        if #available(macOS 26, *) {
            content.background(.black.opacity(0.32), in: shape)
                .glassEffect(.regular, in: shape)
        } else {
            content.background(.ultraThinMaterial, in: shape)
                .background(.black.opacity(0.32), in: shape)
                .overlay(shape.stroke(.white.opacity(0.18), lineWidth: 0.5))
        }
    }
}

private struct QuietButtonStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let hovering: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(reduceMotion ? 1 : configuration.isPressed ? 0.96 : hovering ? 1.04 : 1)
            .opacity(configuration.isPressed ? 0.8 : 1)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.15), value: configuration.isPressed)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.18), value: hovering)
    }
}

final class PreviewSceneView: NSView {
    let scene: WallpaperView
    private let desktopSize: CGSize
    private var option: String
    private var timer: Timer?

    init(wallpaper: Wallpaper, desktopSize: CGSize, topInset: CGFloat) {
        self.desktopSize = desktopSize
        option = wallpaper.savedOption
        scene = WallpaperView(frame: NSRect(origin: .zero, size: desktopSize), topInset: topInset,
                              wallpaper: wallpaper, option: option, still: true)
        super.init(frame: .zero)
        addSubview(scene)
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    deinit { stop() }

    override func layout() {
        super.layout()
        scene.frame = bounds
        scene.setBoundsSize(desktopSize)
    }

    func update(wallpaper: Wallpaper, playing: Bool) {
        let currentOption = wallpaper.savedOption
        if scene.wallpaper != wallpaper {
            option = currentOption
            scene.show(wallpaper, option: option, still: true)
        } else if option != currentOption {
            option = currentOption
            scene.apply(option: option, animated: false)
        }
        if playing && timer == nil {
            let timer = Timer(timeInterval: 1 / 12, repeats: true) { [weak self] _ in
                self?.scene.tick(1 / 12)
            }
            timer.tolerance = 0.01
            RunLoop.main.add(timer, forMode: .common)
            self.timer = timer
        } else if !playing {
            stop()
        }
    }

    func stop() {
        timer?.invalidate()
        timer = nil
    }
}

private struct PreviewScene: NSViewRepresentable {
    let wallpaper: Wallpaper
    let desktopSize: CGSize
    let topInset: CGFloat
    let playing: Bool

    func makeNSView(context: Context) -> PreviewSceneView {
        PreviewSceneView(wallpaper: wallpaper, desktopSize: desktopSize, topInset: topInset)
    }

    func updateNSView(_ view: PreviewSceneView, context: Context) {
        view.update(wallpaper: wallpaper, playing: playing)
    }

    static func dismantleNSView(_ view: PreviewSceneView, coordinator: ()) {
        view.stop()
    }
}
