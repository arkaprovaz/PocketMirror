import AppKit
import Carbon
import SwiftUI

struct SettingsView: View {
    @Bindable var settings: AppSettings
    @Bindable var camera: CameraManager
    @Bindable var audio: AudioMeterManager
    @Bindable var notchManager: NotchTriggerManager

    let onApplyHotKey: () -> Void
    let onApplyNotch: () -> Void
    let onApplyWindowStyle: () -> Void
    let onApplyWindowPosition: () -> Void

    @State private var isRecordingShortcut = false
    @State private var keyMonitor: Any?

    var body: some View {
        TabView {
            generalTab
                .tabItem {
                    Label("General", systemImage: "gearshape")
                }

            windowTab
                .tabItem {
                    Label("Window", systemImage: "macwindow")
                }

            triggersAndIconsTab
                .tabItem {
                    Label("Triggers & Icons", systemImage: "sparkles")
                }
        }
        .padding(16)
        .frame(width: 480, height: 430)
        .onDisappear {
            stopRecordingShortcut()
        }
    }

    private var generalTab: some View {
        Form {
            Section("Devices") {
                Picker("Default Camera", selection: Binding(
                    get: { camera.activeCameraID },
                    set: { camera.selectCamera(id: $0) }
                )) {
                    ForEach(camera.availableCameras) { dev in
                        Text(dev.name).tag(dev.id)
                    }
                }

                Picker("Default Microphone", selection: Binding(
                    get: { audio.activeMicID },
                    set: { audio.selectMic(id: $0) }
                )) {
                    ForEach(audio.availableMics) { mic in
                        Text(mic.name).tag(mic.id)
                    }
                }
            }

            Section("Video & Framing") {
                Toggle("Mirror horizontally (self-view)", isOn: $settings.isMirrored)
                Toggle("Flip vertically", isOn: $settings.isFlippedVertically)
                HStack {
                    Text("Zoom")
                    Slider(value: $settings.zoomLevel, in: 1.0...2.5)
                    Text(String(format: "%.1fx", settings.zoomLevel))
                        .monospacedDigit()
                        .frame(width: 36, alignment: .trailing)
                    if settings.zoomLevel > 1.01 {
                        Button("Reset") {
                            settings.zoomLevel = 1.0
                        }
                        .controlSize(.small)
                    }
                }
                Toggle("Enable Mic Check automatically", isOn: $settings.micCheckEnabled)
            }

            Section("Startup") {
                Toggle("Launch PocketMirror at login", isOn: Binding(
                    get: { settings.launchAtLogin },
                    set: { settings.launchAtLogin = $0 }
                ))
            }
        }
        .formStyle(.grouped)
    }

    private var windowTab: some View {
        Form {
            Section("Appearance") {
                Picker("Aspect Ratio", selection: $settings.aspectRatio) {
                    ForEach(PreviewAspectRatio.allCases) { ratio in
                        Text(ratio.rawValue).tag(ratio)
                    }
                }
                .pickerStyle(.segmented)
                .onChange(of: settings.aspectRatio) { _, _ in onApplyWindowStyle() }

                HStack {
                    Text("Corner Radius")
                    Slider(value: $settings.cornerRadius, in: 0...36)
                    Text("\(Int(settings.cornerRadius))pt")
                        .monospacedDigit()
                        .frame(width: 38, alignment: .trailing)
                }
            }

            Section("Location & Below Notch") {
                Picker("Open Position", selection: $settings.anchorPosition) {
                    ForEach(WindowAnchorPosition.allCases) { pos in
                        Text(pos.rawValue).tag(pos)
                    }
                }
                .onChange(of: settings.anchorPosition) { _, _ in onApplyWindowPosition() }

                Picker("Below-Notch Alignment", selection: $settings.notchAlignment) {
                    ForEach(NotchAlignment.allCases) { alignment in
                        Text(alignment.rawValue).tag(alignment)
                    }
                }
                .pickerStyle(.segmented)
                .onChange(of: settings.notchAlignment) { _, _ in onApplyWindowPosition() }

                HStack {
                    Text("Horizontal Offset")
                    Slider(value: $settings.notchHorizontalOffset, in: -260...260)
                        .onChange(of: settings.notchHorizontalOffset) { _, _ in onApplyWindowPosition() }
                    Text("\(Int(settings.notchHorizontalOffset))pt")
                        .monospacedDigit()
                        .frame(width: 44, alignment: .trailing)
                    if abs(settings.notchHorizontalOffset) > 1 {
                        Button("0") {
                            settings.notchHorizontalOffset = 0
                            onApplyWindowPosition()
                        }
                        .controlSize(.small)
                    }
                }

                HStack {
                    Text("Gap Below Notch")
                    Slider(value: $settings.notchVerticalGap, in: 0...48)
                        .onChange(of: settings.notchVerticalGap) { _, _ in onApplyWindowPosition() }
                    Text("\(Int(settings.notchVerticalGap))pt")
                        .monospacedDigit()
                        .frame(width: 38, alignment: .trailing)
                }
            }

            Section("Behavior") {
                Toggle("Smart Window always on top", isOn: $settings.smartWindowAlwaysOnTop)
                    .onChange(of: settings.smartWindowAlwaysOnTop) { _, _ in onApplyWindowStyle() }
                Toggle("Auto-hide controls when cursor leaves", isOn: $settings.autoHideControls)
            }
        }
        .formStyle(.grouped)
    }

    private var triggersAndIconsTab: some View {
        Form {
            Section("Notch & Camera Edge Trigger") {
                Toggle("Hover & click notch / camera edge to toggle mirror", isOn: $settings.notchTriggerEnabled)
                    .onChange(of: settings.notchTriggerEnabled) { _, _ in onApplyNotch() }

                Toggle("Show ripple & glow effect on hover", isOn: $settings.notchGlowEffectEnabled)
                    .disabled(!settings.notchTriggerEnabled)
                    .onChange(of: settings.notchGlowEffectEnabled) { _, _ in onApplyNotch() }

                HStack {
                    Image(systemName: notchManager.hasNotchDisplay ? "checkmark.circle.fill" : "sparkles")
                        .foregroundStyle(notchManager.hasNotchDisplay ? .green : .accentColor)
                    Text(notchManager.hasNotchDisplay
                         ? "Notch display detected — hover or click the notch anytime."
                         : "No notch detected — top-center camera hot edge active.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Section("Global Keyboard Shortcut") {
                Toggle("Enable global shortcut", isOn: $settings.globalHotKeyEnabled)
                    .onChange(of: settings.globalHotKeyEnabled) { _, _ in onApplyHotKey() }

                HStack {
                    Text("Toggle Mirror")
                    Spacer()
                    Button {
                        if isRecordingShortcut {
                            stopRecordingShortcut()
                        } else {
                            startRecordingShortcut()
                        }
                    } label: {
                        Text(isRecordingShortcut ? "Press keys…" : settings.hotKeyDisplayString)
                            .font(.system(.body, design: .rounded).weight(.medium))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 4)
                            .background(
                                RoundedRectangle(cornerRadius: 6)
                                    .fill(isRecordingShortcut ? Color.accentColor.opacity(0.2) : Color.secondary.opacity(0.15))
                            )
                    }
                    .buttonStyle(.plain)

                    Button("Reset") {
                        settings.hotKeyCode = UInt32(kVK_ANSI_M)
                        settings.hotKeyModifiers = UInt32(cmdKey | shiftKey)
                        onApplyHotKey()
                    }
                    .controlSize(.small)
                }
            }

            Section("Menu Bar Icon") {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 7), spacing: 8) {
                    ForEach(MenuBarIconOption.allCases) { option in
                        Button {
                            settings.menuBarIcon = option
                        } label: {
                            Image(systemName: option.symbolName)
                                .font(.system(size: 16))
                                .frame(width: 34, height: 30)
                                .background(
                                    RoundedRectangle(cornerRadius: 7)
                                        .fill(settings.menuBarIcon == option ? Color.accentColor.opacity(0.22) : Color.secondary.opacity(0.1))
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: 7)
                                        .strokeBorder(settings.menuBarIcon == option ? Color.accentColor : .clear, lineWidth: 1.5)
                                )
                        }
                        .buttonStyle(.plain)
                        .help(option.rawValue)
                    }
                }
                Toggle("Show active green dot in menu bar", isOn: $settings.showActiveIndicatorDot)
            }
        }
        .formStyle(.grouped)
    }

    private func startRecordingShortcut() {
        isRecordingShortcut = true
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
            var carbonMods: UInt32 = 0
            if flags.contains(.command) { carbonMods |= UInt32(cmdKey) }
            if flags.contains(.shift) { carbonMods |= UInt32(shiftKey) }
            if flags.contains(.option) { carbonMods |= UInt32(optionKey) }
            if flags.contains(.control) { carbonMods |= UInt32(controlKey) }

            if event.keyCode == UInt16(kVK_Escape) {
                stopRecordingShortcut()
                return nil
            }

            guard carbonMods != 0 else { return nil }

            settings.hotKeyCode = UInt32(event.keyCode)
            settings.hotKeyModifiers = carbonMods
            onApplyHotKey()
            stopRecordingShortcut()
            return nil
        }
    }

    private func stopRecordingShortcut() {
        isRecordingShortcut = false
        if let monitor = keyMonitor {
            NSEvent.removeMonitor(monitor)
            keyMonitor = nil
        }
    }
}
