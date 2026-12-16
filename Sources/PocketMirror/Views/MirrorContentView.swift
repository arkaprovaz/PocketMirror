import AppKit
import AVFoundation
import SwiftUI

@MainActor
@Observable
final class MirrorHUDVisibility {
    var isMouseInsideWindow: Bool = false
    var isMenuOpen: Bool = false
}

struct MirrorContentView: View {
    @Bindable var settings: AppSettings
    @Bindable var camera: CameraManager
    @Bindable var audio: AudioMeterManager
    @Bindable var hudVisibility: MirrorHUDVisibility

    let isSmartWindow: Bool
    let onOpenSnap: (NSImage) -> Void
    let onOpenSettings: () -> Void
    let onClose: () -> Void

    @State private var showReactionsBar = false
    @State private var reactionAnimator = ReactionAnimator()
    @State private var flashOpacity: Double = 0.0

    private var controlsVisible: Bool {
        !settings.autoHideControls
            || hudVisibility.isMouseInsideWindow
            || hudVisibility.isMenuOpen
            || showReactionsBar
            || camera.authState != .authorized
    }

    var body: some View {
        let clipShape = RoundedRectangle(
            cornerRadius: CGFloat(settings.cornerRadius),
            style: .continuous
        )

        ZStack {
            Group {
                if camera.authState == .denied {
                    permissionDeniedView
                } else if camera.availableCameras.isEmpty && camera.authState == .authorized {
                    noCameraView
                } else {
                    CameraPreviewView(
                        session: camera.session,
                        isMirrored: settings.isMirrored,
                        isFlippedVertically: settings.isFlippedVertically,
                        zoomLevel: settings.zoomLevel
                    )
                    .background(Color.black)
                }
            }

            ReactionOverlayView(particles: reactionAnimator.particles)

            Color.white
                .opacity(flashOpacity)
                .allowsHitTesting(false)

            hudOverlay
                .opacity(controlsVisible ? 1 : 0)
                .allowsHitTesting(controlsVisible)
                .animation(.easeInOut(duration: 0.16), value: controlsVisible)
        }
        .clipShape(clipShape)
        .contentShape(clipShape)
    }

    private var hudOverlay: some View {
        VStack(spacing: 0) {
            // Top bar
            HStack(spacing: 8) {
                cameraMenuPill

                Spacer(minLength: 8)

                liquidGlassGroup(spacing: 6) {
                    hudIconButton(
                        icon: "gearshape.fill",
                        active: false,
                        help: "Preferences"
                    ) {
                        onOpenSettings()
                    }

                    if isSmartWindow {
                        hudIconButton(
                            icon: "xmark",
                            active: false,
                            help: "Close Window"
                        ) {
                            onClose()
                        }
                    }
                }
            }
            .padding(.horizontal, 12)
            .padding(.top, 10)

            Spacer()

            if showReactionsBar {
                reactionsDrawer
                    .padding(.bottom, 8)
            }

            // Bottom bar
            HStack(spacing: 8) {
                micCheckPill

                Spacer(minLength: 8)

                liquidGlassGroup(spacing: 6) {
                    hudIconButton(
                        icon: "hands.sparkles.fill",
                        active: showReactionsBar,
                        help: "Reactions Playground"
                    ) {
                        withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                            showReactionsBar.toggle()
                        }
                    }

                    Button {
                        takeSnap()
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: "camera.fill")
                                .font(.system(size: 11, weight: .semibold))
                            Text("Snap")
                                .font(.system(size: 11.5, weight: .semibold))
                        }
                        .foregroundStyle(.white)
                        .padding(.horizontal, 11)
                        .frame(height: 28)
                        .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .liquidGlassCapsule(interactive: true, active: false)
                    .help("Take Polaroid Snap & Doodle")
                }
            }
            .padding(.horizontal, 12)
            .padding(.bottom, 10)
        }
        .background(
            LinearGradient(
                colors: [
                    .black.opacity(0.32),
                    .clear,
                    .clear,
                    .black.opacity(0.38)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .allowsHitTesting(false)
        )
    }

    private var cameraMenuPill: some View {
        Menu {
            ForEach(camera.availableCameras) { dev in
                Button {
                    camera.selectCamera(id: dev.id)
                } label: {
                    HStack {
                        Text(dev.name)
                        if dev.id == camera.activeCameraID {
                            Image(systemName: "checkmark")
                        }
                    }
                }
            }
            if camera.availableCameras.isEmpty {
                Text("No cameras found")
            }
        } label: {
            HStack(spacing: 6) {
                Circle()
                    .fill(camera.isRunning ? Color.green : Color.orange)
                    .frame(width: 6, height: 6)
                Text(activeCameraShortName)
                    .font(.system(size: 11.5, weight: .medium))
                    .lineLimit(1)
                Image(systemName: "chevron.down")
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.8))
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 10)
            .frame(height: 28)
            .contentShape(Capsule())
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .menuIndicator(.hidden)
        .fixedSize()
        .liquidGlassCapsule(interactive: true, active: false)
        .help("Switch Camera")
    }

    private var activeCameraShortName: String {
        camera.availableCameras.first(where: { $0.id == camera.activeCameraID })?.name ?? "Camera"
    }

    private var micCheckPill: some View {
        HStack(spacing: 7) {
            Button {
                settings.micCheckEnabled.toggle()
                if settings.micCheckEnabled {
                    audio.start()
                } else {
                    audio.stop()
                }
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: settings.micCheckEnabled ? "mic.fill" : "mic.slash.fill")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(settings.micCheckEnabled ? Color.green : Color.white.opacity(0.85))
                    Text("Mic")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(.white)
                }
                .padding(.vertical, 4)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help("Toggle Live Mic Check")

            if settings.micCheckEnabled {
                if audio.authDenied {
                    Button("Allow") {
                        audio.openMicPrivacySettings()
                    }
                    .font(.system(size: 10.5, weight: .semibold))
                    .buttonStyle(.borderedProminent)
                    .controlSize(.mini)
                } else {
                    MicLevelMeterView(level: audio.normalizedLevel, peak: audio.peakLevel)
                        .frame(width: 48, height: 7)

                    Menu {
                        ForEach(audio.availableMics) { mic in
                            Button {
                                audio.selectMic(id: mic.id)
                            } label: {
                                HStack {
                                    Text(mic.name)
                                    if mic.id == audio.activeMicID {
                                        Image(systemName: "checkmark")
                                    }
                                }
                            }
                        }
                    } label: {
                        Image(systemName: "chevron.down")
                            .font(.system(size: 9, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.85))
                            .frame(width: 16, height: 20)
                            .contentShape(Rectangle())
                    }
                    .menuStyle(.button)
                    .buttonStyle(.plain)
                    .menuIndicator(.hidden)
                    .fixedSize()
                    .help("Select Microphone")
                }
            }
        }
        .padding(.horizontal, 10)
        .frame(height: 28)
        .liquidGlassCapsule(interactive: true, active: false)
    }

    private var reactionsDrawer: some View {
        HStack(spacing: 8) {
            ForEach(PlaygroundReaction.allCases) { reaction in
                Button {
                    reactionAnimator.burst(reaction)
                    if let native = reaction.nativeReactionType {
                        camera.performNativeReaction(native)
                    }
                } label: {
                    Text(reaction.rawValue)
                        .font(.system(size: 18))
                        .padding(4)
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .help("Trigger \(reaction.rawValue) reaction")
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 5)
        .liquidGlassCapsule(interactive: true, active: false)
    }

    private func hudIconButton(
        icon: String,
        active: Bool,
        help: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 11.5, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 28, height: 28)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .liquidGlassCircle(interactive: true, active: active)
        .help(help)
    }

    @ViewBuilder
    private func liquidGlassGroup<Content: View>(spacing: CGFloat, @ViewBuilder content: () -> Content) -> some View {
        #if compiler(>=6.2)
        if #available(macOS 26.0, *) {
            GlassEffectContainer(spacing: spacing) {
                HStack(spacing: spacing) {
                    content()
                }
            }
        } else {
            HStack(spacing: spacing) {
                content()
            }
        }
        #else
        HStack(spacing: spacing) {
            content()
        }
        #endif
    }

    private func takeSnap() {
        guard let image = camera.captureSnapshot(
            mirrored: settings.isMirrored,
            flippedVertically: settings.isFlippedVertically
        ) else {
            return
        }
        withAnimation(.easeOut(duration: 0.08)) {
            flashOpacity = 0.85
        }
        withAnimation(.easeIn(duration: 0.25).delay(0.08)) {
            flashOpacity = 0.0
        }
        onOpenSnap(image)
    }

    private var permissionDeniedView: some View {
        VStack(spacing: 12) {
            Image(systemName: "video.slash.fill")
                .font(.system(size: 34))
                .foregroundStyle(.secondary)
            Text("Camera Access Needed")
                .font(.headline)
            Text("Allow PocketMirror to access your camera in System Settings.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 24)
            Button("Open Camera Privacy Settings") {
                camera.openCameraPrivacySettings()
            }
            .buttonStyle(.borderedProminent)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(nsColor: .windowBackgroundColor))
    }

    private var noCameraView: some View {
        VStack(spacing: 10) {
            Image(systemName: "web.camera")
                .font(.system(size: 32))
                .foregroundStyle(.secondary)
            Text("No Camera Detected")
                .font(.headline)
            Text("Connect a webcam or bring your iPhone nearby for Continuity Camera.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 24)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(nsColor: .windowBackgroundColor))
    }
}

private extension View {
    @ViewBuilder
    func liquidGlassCapsule(interactive: Bool, active: Bool) -> some View {
        #if compiler(>=6.2)
        if #available(macOS 26.0, *) {
            let glass: Glass = active
                ? .regular.tint(.accentColor).interactive(interactive)
                : .regular.interactive(interactive)
            self.glassEffect(glass, in: .capsule)
        } else {
            self.background(
                active ? AnyShapeStyle(Color.accentColor.opacity(0.65)) : AnyShapeStyle(.ultraThinMaterial),
                in: Capsule()
            )
        }
        #else
        self.background(
            active ? AnyShapeStyle(Color.accentColor.opacity(0.65)) : AnyShapeStyle(.ultraThinMaterial),
            in: Capsule()
        )
        #endif
    }

    @ViewBuilder
    func liquidGlassCircle(interactive: Bool, active: Bool) -> some View {
        #if compiler(>=6.2)
        if #available(macOS 26.0, *) {
            let glass: Glass = active
                ? .regular.tint(.accentColor).interactive(interactive)
                : .regular.interactive(interactive)
            self.glassEffect(glass, in: .circle)
        } else {
            self.background(
                active ? AnyShapeStyle(Color.accentColor.opacity(0.65)) : AnyShapeStyle(.ultraThinMaterial),
                in: Circle()
            )
        }
        #else
        self.background(
            active ? AnyShapeStyle(Color.accentColor.opacity(0.65)) : AnyShapeStyle(.ultraThinMaterial),
            in: Circle()
        )
        #endif
    }
}

struct MicLevelMeterView: View {
    let level: Double
    let peak: Double

    private let segmentCount = 8

    var body: some View {
        GeometryReader { geo in
            HStack(spacing: 2) {
                ForEach(0..<segmentCount, id: \.self) { index in
                    let threshold = Double(index + 1) / Double(segmentCount)
                    let isLit = level >= threshold - 0.06
                    let isPeak = abs(peak - threshold) < (1.0 / Double(segmentCount)) && peak > 0.08
                    RoundedRectangle(cornerRadius: 1.5)
                        .fill(segmentColor(index: index, isLit: isLit || isPeak))
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
    }

    private func segmentColor(index: Int, isLit: Bool) -> Color {
        guard isLit else { return Color.white.opacity(0.25) }
        if index >= 6 { return .red }
        if index >= 5 { return .yellow }
        return .green
    }
}
