import AppKit
import SwiftUI

private final class NotchHitPanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

/// Open U-shaped contour tracing the left, bottom, and right edges of a MacBook notch.
private struct NotchEdgeContour: Shape {
    var cornerRadius: CGFloat = 10

    func path(in rect: CGRect) -> Path {
        let r = min(cornerRadius, rect.width / 4, rect.height / 2)
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY - r))
        path.addQuadCurve(
            to: CGPoint(x: rect.minX + r, y: rect.maxY),
            control: CGPoint(x: rect.minX, y: rect.maxY)
        )
        path.addLine(to: CGPoint(x: rect.maxX - r, y: rect.maxY))
        path.addQuadCurve(
            to: CGPoint(x: rect.maxX, y: rect.maxY - r),
            control: CGPoint(x: rect.maxX, y: rect.maxY)
        )
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        return path
    }
}

private struct NotchEdgeRevealView: View {
    let isHovered: Bool
    let showHint: Bool
    let isMirrorOpen: Bool
    let isHardwareNotch: Bool
    let isGlowEffectEnabled: Bool
    let triggerWidth: CGFloat
    let triggerHeight: CGFloat
    let revealHeight: CGFloat
    let hoverCycle: Int

    @State private var rippleProgress: CGFloat = 0.0
    @State private var rippleOpacity: Double = 0.0
    @State private var edgeGlowOpacity: Double = 0.0

    var body: some View {
        VStack(spacing: 0) {
            ZStack(alignment: isHardwareNotch ? .center : .top) {
                if isGlowEffectEnabled {
                    if isHardwareNotch {
                        hardwareNotchEdgeEffect
                    } else {
                        cameraHotEdgeEffect
                    }
                }
            }
            .frame(width: triggerWidth, height: triggerHeight)

            ZStack {
                if isHovered && showHint {
                    hintPill
                        .transition(
                            .asymmetric(
                                insertion: .scale(scale: 0.85, anchor: .top)
                                    .combined(with: .offset(y: -8))
                                    .combined(with: .opacity),
                                removal: .opacity
                            )
                        )
                }
            }
            .frame(height: revealHeight, alignment: .top)
            .padding(.top, 5)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .animation(.easeOut(duration: 0.22), value: isHovered)
        .animation(.spring(response: 0.3, dampingFraction: 0.8), value: showHint)
        .onChange(of: hoverCycle) { _, _ in
            guard isHovered else { return }
            startEdgeRipple()
        }
        .onChange(of: isHovered) { _, hovered in
            if !hovered {
                withAnimation(.easeOut(duration: 0.18)) {
                    edgeGlowOpacity = 0.0
                    rippleOpacity = 0.0
                }
                rippleProgress = 0.0
            }
        }
    }

    private var hardwareNotchEdgeEffect: some View {
        ZStack {
            NotchEdgeContour(cornerRadius: 10)
                .stroke(
                    LinearGradient(
                        colors: [
                            Color.white.opacity(0.2),
                            Color.white.opacity(0.92),
                            Color.accentColor.opacity(0.95),
                            Color.white.opacity(0.92),
                            Color.white.opacity(0.2)
                        ],
                        startPoint: .leading,
                        endPoint: .trailing
                    ),
                    style: StrokeStyle(lineWidth: 2.2, lineCap: .round, lineJoin: .round)
                )
                .shadow(color: .white.opacity(0.75), radius: 5)
                .shadow(color: Color.accentColor.opacity(0.65), radius: 9)
                .opacity(edgeGlowOpacity)

            NotchEdgeContour(cornerRadius: 11)
                .stroke(
                    LinearGradient(
                        colors: [
                            .clear,
                            Color.white.opacity(0.95),
                            Color.accentColor.opacity(0.9),
                            Color.white.opacity(0.95),
                            .clear
                        ],
                        startPoint: .leading,
                        endPoint: .trailing
                    ),
                    style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round)
                )
                .scaleEffect(x: 1.0 + rippleProgress * 0.12, y: 1.0 + rippleProgress * 0.26, anchor: .top)
                .opacity(rippleOpacity)
        }
    }

    private var cameraHotEdgeEffect: some View {
        ZStack(alignment: .top) {
            Capsule(style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            .clear,
                            Color.white.opacity(0.92),
                            Color.accentColor,
                            Color.white.opacity(0.92),
                            .clear
                        ],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                )
                .frame(width: triggerWidth * 0.85, height: 3)
                .shadow(color: .white.opacity(0.8), radius: 5, y: 1)
                .shadow(color: Color.accentColor.opacity(0.7), radius: 8, y: 2)
                .opacity(edgeGlowOpacity)
                .padding(.top, 1)

            Capsule(style: .continuous)
                .stroke(
                    LinearGradient(
                        colors: [
                            .clear,
                            Color.white.opacity(0.9),
                            Color.accentColor.opacity(0.85),
                            Color.white.opacity(0.9),
                            .clear
                        ],
                        startPoint: .leading,
                        endPoint: .trailing
                    ),
                    lineWidth: 1.8
                )
                .frame(width: triggerWidth * (0.5 + rippleProgress * 0.55), height: 4 + rippleProgress * 12)
                .opacity(rippleOpacity)
                .padding(.top, 1)
        }
    }

    private var hintPill: some View {
        HStack(spacing: 6) {
            Circle()
                .fill(isMirrorOpen ? Color.green : Color.accentColor)
                .frame(width: 6, height: 6)
            Text(isMirrorOpen ? "Click notch to hide" : "Click to open mirror")
                .font(.system(size: 11, weight: .medium, design: .rounded))
                .foregroundStyle(.white)
        }
        .padding(.horizontal, 11)
        .frame(height: 25)
        .background(Color.black.opacity(0.84), in: Capsule(style: .continuous))
        .overlay(
            Capsule(style: .continuous)
                .strokeBorder(Color.white.opacity(0.24), lineWidth: 0.7)
        )
        .shadow(color: .black.opacity(0.35), radius: 8, y: 3)
    }

    private func startEdgeRipple() {
        edgeGlowOpacity = 0.0
        rippleProgress = 0.0
        rippleOpacity = 0.95

        withAnimation(.easeOut(duration: 0.22)) {
            edgeGlowOpacity = 1.0
        }
        withAnimation(.easeOut(duration: 0.75)) {
            rippleProgress = 1.0
            rippleOpacity = 0.0
        }
    }
}

/// Strictly occupies ONLY the notch / top-bezel hit strip. Zero pixels below the notch.
private final class NotchHitView: NSView {
    var onClick: (() -> Void)?
    var onHoverChanged: ((Bool) -> Void)?
    private var trackingArea: NSTrackingArea?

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
        NSCursor.pointingHand.set()
        onHoverChanged?(true)
    }

    override func mouseExited(with event: NSEvent) {
        NSCursor.arrow.set()
        onHoverChanged?(false)
    }

    override func mouseDown(with event: NSEvent) {
        onClick?()
    }
}

@MainActor
@Observable
final class NotchTriggerManager {
    static let shared = NotchTriggerManager()

    private(set) var hasNotchDisplay: Bool = false
    private(set) var notchScreen: NSScreen?
    private(set) var notchRect: NSRect?
    var isMirrorOpen: Bool = false {
        didSet { updatePeekView() }
    }

    var onNotchClicked: (() -> Void)?

    // Two separate panels so the area below the notch is ALWAYS 100% click-through:
    // 1) hitPanel covers ONLY the physical notch (or thin top-bezel strip on non-notch Macs).
    // 2) visualPanel renders the edge glow, ripple, and dwell hint with ignoresMouseEvents = true.
    private var hitPanel: NotchHitPanel?
    private var visualPanel: NotchHitPanel?
    private var hostingView: NSHostingView<NotchEdgeRevealView>?
    private var screenObserver: NSObjectProtocol?

    private var isHovered: Bool = false
    private var showHint: Bool = false
    private var hoverCycle: Int = 0
    private var dwellTask: Task<Void, Never>?

    private let extraSidePadding: CGFloat = 36
    private let revealHeight: CGFloat = 36
    private let dwellDelay: Duration = .seconds(1.4)

    private init() {
        screenObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.refresh()
            }
        }
        refresh()
    }

    func refresh() {
        detectTriggerZone()
        if AppSettings.shared.notchTriggerEnabled, let rect = notchRect {
            showPanels(at: rect)
        } else {
            hidePanels()
        }
    }

    private func detectTriggerZone() {
        for screen in NSScreen.screens {
            let topInset = screen.safeAreaInsets.top
            guard topInset > 0,
                  let leftRect = screen.auxiliaryTopLeftArea,
                  let rightRect = screen.auxiliaryTopRightArea else {
                continue
            }
            let x = leftRect.maxX
            let width = rightRect.minX - leftRect.maxX
            if width > 40 {
                let y = screen.frame.maxY - topInset
                hasNotchDisplay = true
                notchScreen = screen
                notchRect = NSRect(x: x, y: y, width: width, height: topInset)
                return
            }
        }

        hasNotchDisplay = false
        let fallbackScreen = NSScreen.screens.first(where: {
            $0.localizedName.localizedCaseInsensitiveContains("Built-in")
        }) ?? NSScreen.main ?? NSScreen.screens.first

        if let screen = fallbackScreen {
            let hotWidth: CGFloat = 148
            let hotHeight: CGFloat = 6
            let x = screen.frame.midX - hotWidth / 2
            let y = screen.frame.maxY - hotHeight
            notchScreen = screen
            notchRect = NSRect(x: x, y: y, width: hotWidth, height: hotHeight)
        } else {
            notchScreen = nil
            notchRect = nil
        }
    }

    private func showPanels(at trigger: NSRect) {
        let visualFrame = NSRect(
            x: trigger.minX - extraSidePadding,
            y: trigger.minY - revealHeight,
            width: trigger.width + extraSidePadding * 2,
            height: trigger.height + revealHeight
        )

        if visualPanel == nil {
            let vp = NotchHitPanel(
                contentRect: visualFrame,
                styleMask: [.borderless, .nonactivatingPanel],
                backing: .buffered,
                defer: false
            )
            vp.backgroundColor = .clear
            vp.isOpaque = false
            vp.hasShadow = false
            vp.ignoresMouseEvents = true
            vp.level = .screenSaver
            vp.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]

            let hosting = NSHostingView(
                rootView: NotchEdgeRevealView(
                    isHovered: false,
                    showHint: false,
                    isMirrorOpen: isMirrorOpen,
                    isHardwareNotch: hasNotchDisplay,
                    isGlowEffectEnabled: AppSettings.shared.notchGlowEffectEnabled,
                    triggerWidth: trigger.width,
                    triggerHeight: trigger.height,
                    revealHeight: revealHeight,
                    hoverCycle: 0
                )
            )
            hosting.frame = NSRect(origin: .zero, size: visualFrame.size)
            hosting.autoresizingMask = [.width, .height]
            vp.contentView = hosting

            visualPanel = vp
            hostingView = hosting
        }

        if hitPanel == nil {
            let hp = NotchHitPanel(
                contentRect: trigger,
                styleMask: [.borderless, .nonactivatingPanel],
                backing: .buffered,
                defer: false
            )
            hp.backgroundColor = .clear
            hp.isOpaque = false
            hp.hasShadow = false
            hp.ignoresMouseEvents = false
            hp.level = .screenSaver
            hp.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]

            let hitView = NotchHitView(frame: NSRect(origin: .zero, size: trigger.size))
            hitView.autoresizingMask = [.width, .height]
            hitView.onClick = { [weak self] in
                self?.cancelDwell()
                self?.onNotchClicked?()
            }
            hitView.onHoverChanged = { [weak self] hovered in
                self?.handleHoverChanged(hovered)
            }
            hp.contentView = hitView
            hitPanel = hp
        }

        visualPanel?.setFrame(visualFrame, display: true)
        hitPanel?.setFrame(trigger, display: true)
        updatePeekView()
        visualPanel?.orderFrontRegardless()
        hitPanel?.orderFrontRegardless()
    }

    private func handleHoverChanged(_ hovered: Bool) {
        isHovered = hovered
        cancelDwell()

        if hovered {
            showHint = false
            hoverCycle += 1
            updatePeekView()

            dwellTask = Task { [weak self] in
                try? await Task.sleep(for: self?.dwellDelay ?? .seconds(1.4))
                guard !Task.isCancelled else { return }
                await MainActor.run {
                    guard let self, self.isHovered else { return }
                    self.showHint = true
                    self.updatePeekView()
                }
            }
        } else {
            showHint = false
            updatePeekView()
        }
    }

    private func cancelDwell() {
        dwellTask?.cancel()
        dwellTask = nil
    }

    private func updatePeekView() {
        let width = notchRect?.width ?? 148
        let height = notchRect?.height ?? (hasNotchDisplay ? 32 : 6)
        hostingView?.rootView = NotchEdgeRevealView(
            isHovered: isHovered,
            showHint: showHint,
            isMirrorOpen: isMirrorOpen,
            isHardwareNotch: hasNotchDisplay,
            isGlowEffectEnabled: AppSettings.shared.notchGlowEffectEnabled,
            triggerWidth: width,
            triggerHeight: height,
            revealHeight: revealHeight,
            hoverCycle: hoverCycle
        )
    }

    func containsScreenPoint(_ point: NSPoint) -> Bool {
        guard AppSettings.shared.notchTriggerEnabled, let hitPanel, hitPanel.isVisible else {
            return false
        }
        return hitPanel.frame.contains(point)
    }

    private func hidePanels() {
        cancelDwell()
        isHovered = false
        showHint = false
        hitPanel?.orderOut(nil)
        visualPanel?.orderOut(nil)
    }
}
