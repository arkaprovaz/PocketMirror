import AppKit
import SwiftUI

final class MirrorFloatingPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

final class HoverTrackingHostingView<Content: View>: NSHostingView<Content> {
    var onHoverChanged: ((Bool) -> Void)?
    private var trackingArea: NSTrackingArea?

    override var mouseDownCanMoveWindow: Bool { false }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
        true
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let existing = trackingArea {
            removeTrackingArea(existing)
        }
        let area = NSTrackingArea(
            rect: bounds,
            options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect],
            owner: self,
            userInfo: nil
        )
        addTrackingArea(area)
        trackingArea = area
    }

    override func mouseEntered(with event: NSEvent) {
        super.mouseEntered(with: event)
        onHoverChanged?(true)
    }

    override func mouseExited(with event: NSEvent) {
        super.mouseExited(with: event)
        if let win = window, win.frame.contains(NSEvent.mouseLocation) {
            return
        }
        onHoverChanged?(false)
    }
}

@MainActor
final class AppCoordinator: NSObject, NSWindowDelegate {
    static let shared = AppCoordinator()

    private let settings = AppSettings.shared
    private let camera = CameraManager.shared
    private let audio = AudioMeterManager.shared
    private let hotKey = HotKeyManager.shared
    private let notch = NotchTriggerManager.shared

    private var statusItem: NSStatusItem!
    private var mirrorPanel: MirrorFloatingPanel?
    private var settingsWindow: NSWindow?
    private var snapWindow: NSWindow?

    private var globalClickMonitor: Any?
    private var localKeyMonitor: Any?
    private var menuBeginObserver: NSObjectProtocol?
    private var menuEndObserver: NSObjectProtocol?
    private var isMirrorVisible: Bool = false
    private let hudVisibility = MirrorHUDVisibility()

    private override init() {
        super.init()
    }

    func start() {
        setupStatusItem()
        setupTriggers()
        setupMenuTrackingObservers()
        observeSettingsChanges()
        updateStatusBarAppearance()
    }

    private func setupMenuTrackingObservers() {
        let nc = NotificationCenter.default
        menuBeginObserver = nc.addObserver(
            forName: NSMenu.didBeginTrackingNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, self.isMirrorVisible else { return }
                self.hudVisibility.isMenuOpen = true
            }
        }
        menuEndObserver = nc.addObserver(
            forName: NSMenu.didEndTrackingNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.hudVisibility.isMenuOpen = false
                if let frame = self.mirrorPanel?.frame {
                    self.hudVisibility.isMouseInsideWindow = frame.contains(NSEvent.mouseLocation)
                } else {
                    self.hudVisibility.isMouseInsideWindow = false
                }
            }
        }
    }

    private func setupStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let button = statusItem.button {
            button.target = self
            button.action = #selector(statusItemClicked(_:))
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        }
    }

    private func setupTriggers() {
        hotKey.onHotKeyPressed = { [weak self] in
            self?.toggleMirror(fromNotch: false)
        }
        hotKey.updateRegistration(
            enabled: settings.globalHotKeyEnabled,
            keyCode: settings.hotKeyCode,
            modifiers: settings.hotKeyModifiers
        )

        notch.onNotchClicked = { [weak self] in
            self?.toggleMirror(fromNotch: true)
        }
        notch.refresh()
    }

    private func observeSettingsChanges() {
        func track() {
            withObservationTracking {
                _ = settings.menuBarIcon
                _ = settings.showActiveIndicatorDot
                _ = camera.isRunning
                _ = settings.aspectRatio
                _ = settings.smartWindowAlwaysOnTop
            } onChange: { [weak self] in
                Task { @MainActor [weak self] in
                    self?.updateStatusBarAppearance()
                    self?.applyWindowGeometryAndStyle()
                    track()
                }
            }
        }
        track()
    }

    func updateStatusBarAppearance() {
        guard let button = statusItem.button else { return }
        let symbolConfig = NSImage.SymbolConfiguration(pointSize: 15, weight: .medium)
        guard let baseSymbol = NSImage(
            systemSymbolName: settings.menuBarIcon.symbolName,
            accessibilityDescription: "PocketMirror"
        )?.withSymbolConfiguration(symbolConfig) else {
            return
        }

        if settings.showActiveIndicatorDot && camera.isRunning {
            let size = NSSize(width: 22, height: 18)
            let composite = NSImage(size: size, flipped: false) { rect in
                baseSymbol.isTemplate = true
                let iconSize = baseSymbol.size
                let iconOrigin = NSPoint(
                    x: (rect.width - iconSize.width) / 2 - 1,
                    y: (rect.height - iconSize.height) / 2
                )
                baseSymbol.draw(in: NSRect(origin: iconOrigin, size: iconSize))

                let dotRect = NSRect(x: rect.width - 6.5, y: 2.5, width: 5, height: 5)
                NSColor.systemGreen.setFill()
                NSBezierPath(ovalIn: dotRect).fill()
                return true
            }
            composite.isTemplate = false
            button.image = composite
        } else {
            baseSymbol.isTemplate = true
            button.image = baseSymbol
        }
    }

    @objc private func statusItemClicked(_ sender: NSStatusBarButton) {
        guard let event = NSApp.currentEvent else {
            toggleMirror(fromNotch: false)
            return
        }
        if event.type == .rightMouseUp || event.modifierFlags.contains(.control) {
            showContextMenu()
        } else {
            toggleMirror(fromNotch: false)
        }
    }

    private func showContextMenu() {
        let menu = NSMenu()

        let toggleTitle = isMirrorVisible ? "Hide Mirror" : "Show Mirror"
        let toggleItem = NSMenuItem(title: toggleTitle, action: #selector(menuToggleMirror), keyEquivalent: "")
        toggleItem.target = self
        menu.addItem(toggleItem)

        let modeTitle = settings.isSmartWindowMode ? "Switch to Menu Bar Popover Mode" : "Pop Out Smart Window"
        let modeItem = NSMenuItem(title: modeTitle, action: #selector(menuToggleSmartWindowMode), keyEquivalent: "")
        modeItem.target = self
        menu.addItem(modeItem)

        let onTopItem = NSMenuItem(title: "Keep Window Always on Top", action: #selector(menuToggleAlwaysOnTop), keyEquivalent: "")
        onTopItem.target = self
        onTopItem.state = settings.smartWindowAlwaysOnTop ? .on : .off
        menu.addItem(onTopItem)

        // Position submenu
        let posMenu = NSMenu()
        for pos in WindowAnchorPosition.allCases {
            let item = NSMenuItem(title: pos.rawValue, action: #selector(menuSelectPosition(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = pos.rawValue
            item.state = settings.anchorPosition == pos ? .on : .off
            posMenu.addItem(item)
        }
        let posRoot = NSMenuItem(title: "Window Location", action: nil, keyEquivalent: "")
        posRoot.submenu = posMenu
        menu.addItem(posRoot)

        let snapItem = NSMenuItem(title: "Take Snap…", action: #selector(menuTakeSnap), keyEquivalent: "")
        snapItem.target = self
        snapItem.isEnabled = isMirrorVisible && camera.isRunning
        menu.addItem(snapItem)

        menu.addItem(.separator())

        let micItem = NSMenuItem(title: "Mic Check", action: #selector(menuToggleMicCheck), keyEquivalent: "")
        micItem.target = self
        micItem.state = settings.micCheckEnabled ? .on : .off
        menu.addItem(micItem)

        let prefsItem = NSMenuItem(title: "Preferences…", action: #selector(menuOpenPreferences), keyEquivalent: ",")
        prefsItem.target = self
        menu.addItem(prefsItem)

        menu.addItem(.separator())

        let quitItem = NSMenuItem(title: "Quit PocketMirror", action: #selector(menuQuit), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)

        statusItem.menu = menu
        statusItem.button?.performClick(nil)
        statusItem.menu = nil
    }

    @objc private func menuToggleMirror() { toggleMirror(fromNotch: false) }

    @objc private func menuToggleSmartWindowMode() {
        toggleSmartWindowMode()
        if !isMirrorVisible {
            showMirror(fromNotch: false)
        }
    }

    @objc private func menuToggleAlwaysOnTop() {
        settings.smartWindowAlwaysOnTop.toggle()
        if !settings.isSmartWindowMode && settings.smartWindowAlwaysOnTop {
            settings.isSmartWindowMode = true
        }
        if let panel = mirrorPanel {
            applyPanelBehavior(panel)
        }
        refreshPanelContent()
    }

    @objc private func menuSelectPosition(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String,
              let pos = WindowAnchorPosition(rawValue: raw) else { return }
        settings.anchorPosition = pos
        repositionVisibleMirror(fromNotch: pos == .underNotch)
    }

    @objc private func menuTakeSnap() {
        if let image = camera.captureSnapshot(
            mirrored: settings.isMirrored,
            flippedVertically: settings.isFlippedVertically
        ) {
            openSnapEditor(with: image)
        }
    }

    @objc private func menuToggleMicCheck() {
        settings.micCheckEnabled.toggle()
        if isMirrorVisible {
            if settings.micCheckEnabled {
                audio.start()
            } else {
                audio.stop()
            }
        }
    }

    @objc private func menuOpenPreferences() {
        openPreferences()
    }

    @objc private func menuQuit() {
        NSApp.terminate(nil)
    }

    func toggleMirror(fromNotch: Bool) {
        if isMirrorVisible {
            hideMirror()
        } else {
            showMirror(fromNotch: fromNotch)
        }
    }

    func showMirror(fromNotch: Bool) {
        ensureMirrorPanel()
        guard let panel = mirrorPanel else { return }

        let targetFrame = computePanelFrame(fromNotch: fromNotch)
        panel.setFrame(targetFrame, display: true)
        applyPanelBehavior(panel)

        panel.alphaValue = 0
        panel.orderFrontRegardless()
        if settings.isSmartWindowMode {
            panel.makeKey()
        }

        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.14
            panel.animator().alphaValue = 1.0
        }

        isMirrorVisible = true
        notch.isMirrorOpen = true
        hudVisibility.isMouseInsideWindow = targetFrame.contains(NSEvent.mouseLocation)
        camera.start()
        if settings.micCheckEnabled {
            audio.start()
        }
        installDismissMonitorsIfNeeded()
        updateStatusBarAppearance()
    }

    func hideMirror() {
        guard let panel = mirrorPanel, isMirrorVisible else { return }
        if settings.isSmartWindowMode || settings.anchorPosition == .remembered {
            settings.savedSmartWindowOrigin = panel.frame.origin
            settings.savedSmartWindowWidth = Double(panel.frame.width)
        }

        removeDismissMonitors()
        isMirrorVisible = false
        notch.isMirrorOpen = false
        hudVisibility.isMouseInsideWindow = false
        hudVisibility.isMenuOpen = false
        camera.stop()
        audio.stop()
        updateStatusBarAppearance()

        NSAnimationContext.runAnimationGroup({ ctx in
            ctx.duration = 0.12
            panel.animator().alphaValue = 0
        }, completionHandler: {
            Task { @MainActor in
                panel.orderOut(nil)
            }
        })
    }

    func toggleSmartWindowMode() {
        settings.isSmartWindowMode.toggle()
        guard let panel = mirrorPanel else { return }
        applyPanelBehavior(panel)
        if settings.isSmartWindowMode {
            removeDismissMonitors()
            panel.makeKey()
        } else {
            installDismissMonitorsIfNeeded()
        }
        refreshPanelContent()
    }

    private func ensureMirrorPanel() {
        if mirrorPanel != nil {
            refreshPanelContent()
            return
        }

        let initialSize = defaultPanelSize()
        let panel = MirrorFloatingPanel(
            contentRect: NSRect(origin: .zero, size: initialSize),
            styleMask: [.borderless, .nonactivatingPanel, .resizable],
            backing: .buffered,
            defer: false
        )
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.isMovableByWindowBackground = false
        panel.minSize = NSSize(width: 200, height: 150)
        panel.maxSize = NSSize(width: 900, height: 900)
        panel.delegate = self

        mirrorPanel = panel
        refreshPanelContent()
    }

    private func refreshPanelContent() {
        guard let panel = mirrorPanel else { return }
        let rootView = MirrorContentView(
            settings: settings,
            camera: camera,
            audio: audio,
            hudVisibility: hudVisibility,
            isSmartWindow: settings.isSmartWindowMode,
            onOpenSnap: { [weak self] image in
                self?.openSnapEditor(with: image)
            },
            onOpenSettings: { [weak self] in
                self?.openPreferences()
            },
            onClose: { [weak self] in
                self?.hideMirror()
            }
        )
        let hosting = HoverTrackingHostingView(rootView: rootView)
        hosting.onHoverChanged = { [weak self] hovering in
            self?.hudVisibility.isMouseInsideWindow = hovering
        }
        panel.contentView = hosting
    }

    private func applyPanelBehavior(_ panel: MirrorFloatingPanel) {
        if settings.isSmartWindowMode {
            panel.level = settings.smartWindowAlwaysOnTop ? .floating : .normal
            panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
            panel.styleMask.insert(.resizable)
        } else {
            panel.level = .popUpMenu
            panel.collectionBehavior = [.canJoinAllSpaces, .transient]
        }
    }

    private func applyWindowGeometryAndStyle() {
        guard let panel = mirrorPanel else { return }
        applyPanelBehavior(panel)
        guard isMirrorVisible else { return }

        let currentFrame = panel.frame
        let newSize = sizeForWidth(currentFrame.width)
        let deltaH = newSize.height - currentFrame.height
        let updated = NSRect(
            x: currentFrame.origin.x,
            y: currentFrame.origin.y - deltaH,
            width: newSize.width,
            height: newSize.height
        )
        panel.setFrame(updated, display: true, animate: true)
    }

    private func repositionVisibleMirror(fromNotch: Bool) {
        guard isMirrorVisible, let panel = mirrorPanel else { return }
        let target = computePanelFrame(fromNotch: fromNotch, preservingCurrentWidth: panel.frame.width)
        panel.setFrame(target, display: true, animate: true)
    }

    private func defaultPanelSize() -> NSSize {
        let width: CGFloat = settings.isSmartWindowMode ? CGFloat(settings.savedSmartWindowWidth) : 340
        return sizeForWidth(width)
    }

    private func sizeForWidth(_ width: CGFloat) -> NSSize {
        let ratio = settings.aspectRatio.ratio
        return NSSize(width: width, height: round(width / ratio))
    }

    private func computePanelFrame(fromNotch: Bool, preservingCurrentWidth: CGFloat? = nil) -> NSRect {
        let size = preservingCurrentWidth.map { sizeForWidth($0) } ?? defaultPanelSize()
        let activeScreen = NSScreen.main ?? NSScreen.screens.first!

        if fromNotch {
            return belowNotchFrame(size: size, fallbackScreen: activeScreen)
        }

        if settings.isSmartWindowMode && settings.anchorPosition == .remembered,
           let savedOrigin = settings.savedSmartWindowOrigin {
            let candidate = NSRect(origin: savedOrigin, size: size)
            if NSScreen.screens.contains(where: { $0.visibleFrame.intersects(candidate) }) {
                return candidate
            }
        }

        switch settings.anchorPosition {
        case .menuBar:
            if let button = statusItem.button, let buttonWin = button.window {
                let buttonFrame = buttonWin.frame
                let screen = buttonWin.screen ?? activeScreen
                let x = buttonFrame.midX - size.width / 2
                let y = buttonFrame.minY - size.height - 6
                return clampFrame(NSRect(x: x, y: y, width: size.width, height: size.height), to: screen.visibleFrame)
            }
        case .underNotch:
            return belowNotchFrame(size: size, fallbackScreen: activeScreen)
        case .topRight:
            let vf = activeScreen.visibleFrame
            return NSRect(x: vf.maxX - size.width - 16, y: vf.maxY - size.height - 12, width: size.width, height: size.height)
        case .bottomRight:
            let vf = activeScreen.visibleFrame
            return NSRect(x: vf.maxX - size.width - 16, y: vf.minY + 16, width: size.width, height: size.height)
        case .bottomLeft:
            let vf = activeScreen.visibleFrame
            return NSRect(x: vf.minX + 16, y: vf.minY + 16, width: size.width, height: size.height)
        case .remembered:
            if let saved = settings.savedSmartWindowOrigin {
                let rect = NSRect(origin: saved, size: size)
                if NSScreen.screens.contains(where: { $0.visibleFrame.intersects(rect) }) {
                    return rect
                }
            }
        }

        let vf = activeScreen.visibleFrame
        return NSRect(x: vf.midX - size.width / 2, y: vf.maxY - size.height - 16, width: size.width, height: size.height)
    }

    private func belowNotchFrame(size: NSSize, fallbackScreen: NSScreen) -> NSRect {
        let screen = notch.notchScreen ?? fallbackScreen
        let topBarHeight = max(screen.safeAreaInsets.top, 28)
        let anchorRect = notch.notchRect ?? NSRect(
            x: screen.frame.midX - 90,
            y: screen.frame.maxY - topBarHeight,
            width: 180,
            height: topBarHeight
        )

        var x: CGFloat
        switch settings.notchAlignment {
        case .left:
            x = anchorRect.minX - size.width * 0.25
        case .center:
            x = anchorRect.midX - size.width / 2
        case .right:
            x = anchorRect.maxX - size.width * 0.75
        }
        x += CGFloat(settings.notchHorizontalOffset)

        let y = screen.frame.maxY - topBarHeight - size.height - CGFloat(settings.notchVerticalGap)
        return clampFrame(NSRect(x: x, y: y, width: size.width, height: size.height), to: screen.visibleFrame)
    }

    private func clampFrame(_ frame: NSRect, to bounds: NSRect) -> NSRect {
        var r = frame
        if r.maxX > bounds.maxX - 8 { r.origin.x = bounds.maxX - r.width - 8 }
        if r.minX < bounds.minX + 8 { r.origin.x = bounds.minX + 8 }
        if r.minY < bounds.minY + 8 { r.origin.y = bounds.minY + 8 }
        return r
    }

    private func installDismissMonitorsIfNeeded() {
        removeDismissMonitors()
        guard !settings.isSmartWindowMode else { return }

        globalClickMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, self.isMirrorVisible, !self.settings.isSmartWindowMode else { return }
                if self.snapWindow?.isVisible == true || self.settingsWindow?.isVisible == true {
                    return
                }
                let mouseLoc = NSEvent.mouseLocation
                if let panelFrame = self.mirrorPanel?.frame, panelFrame.contains(mouseLoc) {
                    return
                }
                if let buttonWin = self.statusItem.button?.window, buttonWin.frame.contains(mouseLoc) {
                    return
                }
                if self.notch.containsScreenPoint(mouseLoc) {
                    return
                }
                self.hideMirror()
            }
        }

        localKeyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            if event.keyCode == 53, self?.isMirrorVisible == true, self?.settings.isSmartWindowMode == false {
                self?.hideMirror()
                return nil
            }
            return event
        }
    }

    private func removeDismissMonitors() {
        if let m = globalClickMonitor {
            NSEvent.removeMonitor(m)
            globalClickMonitor = nil
        }
        if let m = localKeyMonitor {
            NSEvent.removeMonitor(m)
            localKeyMonitor = nil
        }
    }

    func windowDidMove(_ notification: Notification) {
        guard let panel = notification.object as? MirrorFloatingPanel else { return }
        if settings.isSmartWindowMode || settings.anchorPosition == .remembered {
            settings.savedSmartWindowOrigin = panel.frame.origin
        }
    }

    func windowDidResize(_ notification: Notification) {
        guard let panel = notification.object as? MirrorFloatingPanel else { return }
        if settings.isSmartWindowMode {
            settings.savedSmartWindowWidth = Double(panel.frame.width)
            settings.savedSmartWindowOrigin = panel.frame.origin
        }
    }

    func openSnapEditor(with image: NSImage) {
        let session = SnapSession(image: image)
        let view = SnapEditorView(snap: session) { [weak self] in
            self?.snapWindow?.close()
        }

        if snapWindow == nil {
            let win = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 410, height: 470),
                styleMask: [.titled, .closable, .miniaturizable],
                backing: .buffered,
                defer: false
            )
            win.title = "Snap Studio"
            win.isReleasedWhenClosed = false
            win.level = .floating
            snapWindow = win
        }

        snapWindow?.contentView = NSHostingView(rootView: view)
        snapWindow?.center()
        snapWindow?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    func openPreferences() {
        if settingsWindow == nil {
            let win = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 480, height: 430),
                styleMask: [.titled, .closable],
                backing: .buffered,
                defer: false
            )
            win.title = "PocketMirror Preferences"
            win.isReleasedWhenClosed = false
            win.level = .floating
            settingsWindow = win
        }

        let view = SettingsView(
            settings: settings,
            camera: camera,
            audio: audio,
            notchManager: notch,
            onApplyHotKey: { [weak self] in
                guard let self else { return }
                self.hotKey.updateRegistration(
                    enabled: self.settings.globalHotKeyEnabled,
                    keyCode: self.settings.hotKeyCode,
                    modifiers: self.settings.hotKeyModifiers
                )
            },
            onApplyNotch: { [weak self] in
                self?.notch.refresh()
            },
            onApplyWindowStyle: { [weak self] in
                self?.applyWindowGeometryAndStyle()
            },
            onApplyWindowPosition: { [weak self] in
                guard let self else { return }
                self.repositionVisibleMirror(fromNotch: self.settings.anchorPosition == .underNotch)
            }
        )

        settingsWindow?.contentView = NSHostingView(rootView: view)
        settingsWindow?.center()
        settingsWindow?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }
}
