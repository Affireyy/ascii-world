import AppKit
import SwiftUI
import Combine

final class ControlPanelBridge: NSObject, ObservableObject, NSWindowDelegate {
    let menu: NSMenu
    let wallpaperItems: [Wallpaper: NSMenuItem]
    private var window: NSWindow?
    private let visibilityKey = "hiddenMenuWallpapers"
    private let openItem: NSMenuItem
    @Published var section = "Wallpapers"
    @Published var hovering: Wallpaper?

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

    func item(_ action: String) -> NSMenuItem? {
        menu.items.first { $0.action.map(NSStringFromSelector) == action }
    }

    var options: [NSMenuItem] {
        menu.item(withTitle: "Wallpaper Options")?.submenu?.items ?? []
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
            let panel = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1060, height: 720),
                                 styleMask: [.titled, .closable, .miniaturizable, .resizable],
                                 backing: .buffered, defer: false)
            panel.title = "Ascii World"
            panel.minSize = NSSize(width: 780, height: 560)
            panel.isReleasedWhenClosed = false
            panel.delegate = self
            panel.contentView = NSHostingView(rootView: ControlPanel(bridge: self))
            panel.center()
            window = panel
        }
        menu.delegate?.menuNeedsUpdate?(menu)
        objectWillChange.send()
        window?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    func windowWillClose(_ notification: Notification) {
        hovering = nil
        window?.contentView = nil
        window = nil
    }

    func windowDidResignKey(_ notification: Notification) {
        hovering = nil
    }
}

private struct ControlPanel: View {
    @ObservedObject var bridge: ControlPanelBridge
    private let refresh = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    var body: some View {
        HStack(spacing: 0) {
            sidebar
            Divider()
            if bridge.section == "Wallpapers" { gallery } else { settings }
        }
        .frame(minWidth: 780, minHeight: 560)
        .background(Color(nsColor: .windowBackgroundColor))
        .onReceive(refresh) { _ in
            guard NSApp.keyWindow?.title == "Ascii World" else { return }
            bridge.menu.delegate?.menuNeedsUpdate?(bridge.menu)
            bridge.objectWillChange.send()
        }
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                Image(systemName: "sparkles.rectangle.stack.fill")
                    .font(.system(size: 19, weight: .semibold))
                    .foregroundStyle(.pink)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Ascii World").font(.headline)
                    Text("YOUR DESKTOP, ALIVE").font(.system(size: 9, weight: .bold)).foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal, 12).padding(.top, 24).padding(.bottom, 24)
            nav("Wallpapers", "square.grid.2x2")
            nav("Settings", "slider.horizontal.3")
            Spacer()
            Text("MADE OF LITTLE MOMENTS")
                .font(.system(size: 9, weight: .bold))
                .foregroundStyle(.tertiary)
                .padding(12)
        }
        .frame(width: 205)
        .frame(maxHeight: .infinity)
        .background(.regularMaterial)
    }

    private func nav(_ title: String, _ symbol: String) -> some View {
        Button { bridge.section = title } label: {
            Label(title, systemImage: symbol)
                .font(.system(size: 13, weight: .medium))
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 12).padding(.vertical, 9)
                .background(bridge.section == title ? Color.primary.opacity(0.09) : .clear,
                            in: RoundedRectangle(cornerRadius: 9))
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 10)
    }

    private var gallery: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                HStack(alignment: .bottom) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("YOUR COLLECTION")
                            .font(.system(size: 10, weight: .bold)).tracking(1.4).foregroundStyle(.secondary)
                        Text("Wallpapers").font(.system(size: 30, weight: .bold))
                        Text("A little world for every mood. Hover to see it move.")
                            .font(.subheadline).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Text("\(Wallpaper.allCases.count) WALLPAPERS")
                        .font(.system(size: 10, weight: .semibold)).foregroundStyle(.secondary)
                }
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 220), spacing: 16)], spacing: 20) {
                    ForEach(Wallpaper.allCases, id: \.rawValue) { wallpaper in
                        WallpaperCard(bridge: bridge, wallpaper: wallpaper, selected: bridge.selected == wallpaper) {
                            bridge.perform(bridge.wallpaperItems[wallpaper])
                        }
                    }
                }
                Text("Previews show default settings and may not loop seamlessly.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            .padding(28)
        }
    }

    private var settings: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("MAKE IT YOURS").font(.system(size: 10, weight: .bold))
                        .tracking(1.4).foregroundStyle(.secondary)
                    Text("Settings").font(.system(size: 30, weight: .bold))
                    Text("Everything in one place. Changes also appear in the menu bar.")
                        .foregroundStyle(.secondary)
                }
                GroupBox("Wallpaper options") {
                    VStack(alignment: .leading, spacing: 12) {
                        Text(bridge.selected.rawValue).font(.headline)
                        Picker("Style", selection: Binding(
                            get: { bridge.options.first { $0.state == .on }?.title ?? "" },
                            set: { value in bridge.perform(bridge.options.first { $0.title == value }) }
                        )) {
                            ForEach(bridge.options, id: \.title) { option in Text(option.title).tag(option.title) }
                        }
                        HStack {
                            actionButton("Pause / Resume", "togglePause")
                            actionButton("Restart animation", "regrow")
                        }
                    }.frame(maxWidth: .infinity, alignment: .leading).padding(10)
                }
                GroupBox("Menu bar wallpapers") {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Choose which wallpapers appear in the menu bar. All remain available in the gallery.")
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
            }.padding(28).frame(maxWidth: 720, alignment: .leading)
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

private struct WallpaperCard: View {
    @ObservedObject var bridge: ControlPanelBridge
    let wallpaper: Wallpaper
    let selected: Bool
    let select: () -> Void

    private var resource: String {
        switch wallpaper {
        case .garden: return "garden"
        case .bloom: return "bloom"
        case .blackHole: return "black-hole"
        case .petalDrift: return "petal-drift"
        case .rainstorm: return "rainstorm"
        case .japaneseLandscape: return "japanese-landscape"
        case .starrySky: return "starry-sky"
        }
    }

    var body: some View {
        Button(action: select) {
            VStack(alignment: .leading, spacing: 9) {
                ZStack(alignment: .topTrailing) {
                    GeometryReader { geometry in
                        PreviewImage(resource: resource, playing: bridge.hovering == wallpaper)
                            .frame(width: geometry.size.width, height: geometry.size.height)
                    }
                        .aspectRatio(16.0 / 9.0, contentMode: .fit)
                        .background(.black)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                    if selected {
                        Label("Active", systemImage: "checkmark")
                            .font(.system(size: 10, weight: .semibold))
                            .padding(.horizontal, 9).padding(.vertical, 5)
                            .modifier(GlassBadge())
                            .padding(9)
                    }
                }
                HStack {
                    Text(wallpaper.rawValue).font(.system(size: 13, weight: .semibold))
                    Spacer()
                    if selected { Image(systemName: "checkmark.circle.fill").foregroundStyle(.pink) }
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { inside in
            if inside { bridge.hovering = wallpaper }
            else if bridge.hovering == wallpaper { bridge.hovering = nil }
        }
        .onDisappear { if bridge.hovering == wallpaper { bridge.hovering = nil } }
    }
}

private struct GlassBadge: ViewModifier {
    @ViewBuilder func body(content: Content) -> some View {
        if #available(macOS 26, *) {
            content.glassEffect(.regular, in: Capsule())
        } else {
            content.background(.regularMaterial, in: Capsule())
        }
    }
}

private final class PreviewImageView: NSImageView {
    override var intrinsicContentSize: NSSize {
        NSSize(width: NSView.noIntrinsicMetric, height: NSView.noIntrinsicMetric)
    }
}

private struct PreviewImage: NSViewRepresentable {
    let resource: String
    let playing: Bool

    func makeNSView(context: Context) -> PreviewImageView {
        let view = PreviewImageView()
        view.imageScaling = .scaleProportionallyUpOrDown
        if let url = Bundle.main.url(forResource: resource, withExtension: "gif"),
           let image = NSImage(contentsOf: url) {
            view.image = image
        } else {
            NSLog("Ascii World: missing wallpaper preview %@", resource)
        }
        return view
    }

    func updateNSView(_ view: PreviewImageView, context: Context) {
        view.animates = playing && view.window?.isKeyWindow == true
    }
}
