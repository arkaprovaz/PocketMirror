import AppKit
import Carbon
import ServiceManagement
import SwiftUI

enum PreviewAspectRatio: String, CaseIterable, Codable, Identifiable {
    case standard4x3 = "4:3"
    case wide16x9 = "16:9"
    case square1x1 = "1:1"
    case portrait9x16 = "3:4"

    var id: String { rawValue }

    var ratio: CGFloat {
        switch self {
        case .standard4x3: return 4.0 / 3.0
        case .wide16x9: return 16.0 / 9.0
        case .square1x1: return 1.0
        case .portrait9x16: return 3.0 / 4.0
        }
    }
}

enum WindowAnchorPosition: String, CaseIterable, Codable, Identifiable {
    case menuBar = "Menu Bar Icon"
    case underNotch = "Below Notch"
    case topRight = "Top Right"
    case bottomRight = "Bottom Right"
    case bottomLeft = "Bottom Left"
    case remembered = "Remember Last Position"

    var id: String { rawValue }
}

enum NotchAlignment: String, CaseIterable, Codable, Identifiable {
    case left = "Left"
    case center = "Center"
    case right = "Right"

    var id: String { rawValue }
}

enum MenuBarIconOption: String, CaseIterable, Codable, Identifiable {
    case mirror = "Mirror"
    case camera = "Camera"
    case aperture = "Aperture"
    case eye = "Eye"
    case sparkles = "Sparkles"
    case smile = "Smile"
    case glasses = "Glasses"

    var id: String { rawValue }

    var symbolName: String {
        switch self {
        case .mirror: return "rectangle.portrait.inset.filled"
        case .camera: return "web.camera.fill"
        case .aperture: return "camera.aperture"
        case .eye: return "eye.fill"
        case .sparkles: return "sparkles"
        case .smile: return "face.smiling.inverse"
        case .glasses: return "eyeglasses"
        }
    }
}

@MainActor
@Observable
final class AppSettings {
    static let shared = AppSettings()

    private let defaults = UserDefaults.standard

    var selectedCameraID: String {
        didSet { defaults.set(selectedCameraID, forKey: Keys.selectedCameraID) }
    }

    var selectedMicID: String {
        didSet { defaults.set(selectedMicID, forKey: Keys.selectedMicID) }
    }

    var isMirrored: Bool {
        didSet { defaults.set(isMirrored, forKey: Keys.isMirrored) }
    }

    var isFlippedVertically: Bool {
        didSet { defaults.set(isFlippedVertically, forKey: Keys.isFlippedVertically) }
    }

    var zoomLevel: Double {
        didSet { defaults.set(zoomLevel, forKey: Keys.zoomLevel) }
    }

    var cornerRadius: Double {
        didSet { defaults.set(cornerRadius, forKey: Keys.cornerRadius) }
    }

    var aspectRatio: PreviewAspectRatio {
        didSet { defaults.set(aspectRatio.rawValue, forKey: Keys.aspectRatio) }
    }

    var anchorPosition: WindowAnchorPosition {
        didSet { defaults.set(anchorPosition.rawValue, forKey: Keys.anchorPosition) }
    }

    var notchAlignment: NotchAlignment {
        didSet { defaults.set(notchAlignment.rawValue, forKey: Keys.notchAlignment) }
    }

    var notchVerticalGap: Double {
        didSet { defaults.set(notchVerticalGap, forKey: Keys.notchVerticalGap) }
    }

    var notchHorizontalOffset: Double {
        didSet { defaults.set(notchHorizontalOffset, forKey: Keys.notchHorizontalOffset) }
    }

    var smartWindowAlwaysOnTop: Bool {
        didSet { defaults.set(smartWindowAlwaysOnTop, forKey: Keys.smartWindowAlwaysOnTop) }
    }

    var autoHideControls: Bool {
        didSet { defaults.set(autoHideControls, forKey: Keys.autoHideControls) }
    }

    var micCheckEnabled: Bool {
        didSet { defaults.set(micCheckEnabled, forKey: Keys.micCheckEnabled) }
    }

    var notchTriggerEnabled: Bool {
        didSet { defaults.set(notchTriggerEnabled, forKey: Keys.notchTriggerEnabled) }
    }

    var notchGlowEffectEnabled: Bool {
        didSet { defaults.set(notchGlowEffectEnabled, forKey: Keys.notchGlowEffectEnabled) }
    }

    var menuBarIcon: MenuBarIconOption {
        didSet { defaults.set(menuBarIcon.rawValue, forKey: Keys.menuBarIcon) }
    }

    var showActiveIndicatorDot: Bool {
        didSet { defaults.set(showActiveIndicatorDot, forKey: Keys.showActiveIndicatorDot) }
    }

    var globalHotKeyEnabled: Bool {
        didSet { defaults.set(globalHotKeyEnabled, forKey: Keys.globalHotKeyEnabled) }
    }

    var hotKeyCode: UInt32 {
        didSet { defaults.set(Int(hotKeyCode), forKey: Keys.hotKeyCode) }
    }

    var hotKeyModifiers: UInt32 {
        didSet { defaults.set(Int(hotKeyModifiers), forKey: Keys.hotKeyModifiers) }
    }

    var isSmartWindowMode: Bool {
        didSet { defaults.set(isSmartWindowMode, forKey: Keys.isSmartWindowMode) }
    }

    var savedSmartWindowOrigin: CGPoint? {
        didSet {
            if let origin = savedSmartWindowOrigin {
                defaults.set(NSStringFromPoint(origin), forKey: Keys.savedSmartWindowOrigin)
            } else {
                defaults.removeObject(forKey: Keys.savedSmartWindowOrigin)
            }
        }
    }

    var savedSmartWindowWidth: Double {
        didSet { defaults.set(savedSmartWindowWidth, forKey: Keys.savedSmartWindowWidth) }
    }

    var launchAtLogin: Bool {
        get { SMAppService.mainApp.status == .enabled }
        set {
            do {
                if newValue {
                    try SMAppService.mainApp.register()
                } else {
                    try SMAppService.mainApp.unregister()
                }
            } catch {
                // Ignore if running outside signed bundle or blocked
            }
        }
    }

    var hotKeyDisplayString: String {
        var parts: [String] = []
        if (hotKeyModifiers & UInt32(controlKey)) != 0 { parts.append("⌃") }
        if (hotKeyModifiers & UInt32(optionKey)) != 0 { parts.append("⌥") }
        if (hotKeyModifiers & UInt32(shiftKey)) != 0 { parts.append("⇧") }
        if (hotKeyModifiers & UInt32(cmdKey)) != 0 { parts.append("⌘") }
        parts.append(Self.keyName(for: hotKeyCode))
        return parts.joined()
    }

    private enum Keys {
        static let selectedCameraID = "selectedCameraID"
        static let selectedMicID = "selectedMicID"
        static let isMirrored = "isMirrored"
        static let isFlippedVertically = "isFlippedVertically"
        static let zoomLevel = "zoomLevel"
        static let cornerRadius = "cornerRadius"
        static let aspectRatio = "aspectRatio"
        static let anchorPosition = "anchorPosition"
        static let notchAlignment = "notchAlignment"
        static let notchVerticalGap = "notchVerticalGap"
        static let notchHorizontalOffset = "notchHorizontalOffset"
        static let smartWindowAlwaysOnTop = "smartWindowAlwaysOnTop"
        static let autoHideControls = "autoHideControls"
        static let micCheckEnabled = "micCheckEnabled"
        static let notchTriggerEnabled = "notchTriggerEnabled"
        static let notchGlowEffectEnabled = "notchGlowEffectEnabled"
        static let menuBarIcon = "menuBarIcon"
        static let showActiveIndicatorDot = "showActiveIndicatorDot"
        static let globalHotKeyEnabled = "globalHotKeyEnabled"
        static let hotKeyCode = "hotKeyCode"
        static let hotKeyModifiers = "hotKeyModifiers"
        static let isSmartWindowMode = "isSmartWindowMode"
        static let savedSmartWindowOrigin = "savedSmartWindowOrigin"
        static let savedSmartWindowWidth = "savedSmartWindowWidth"
    }

    private init() {
        selectedCameraID = defaults.string(forKey: Keys.selectedCameraID) ?? ""
        selectedMicID = defaults.string(forKey: Keys.selectedMicID) ?? ""
        isMirrored = defaults.object(forKey: Keys.isMirrored) as? Bool ?? true
        isFlippedVertically = defaults.bool(forKey: Keys.isFlippedVertically)
        zoomLevel = defaults.object(forKey: Keys.zoomLevel) as? Double ?? 1.0
        cornerRadius = defaults.object(forKey: Keys.cornerRadius) as? Double ?? 22.0
        aspectRatio = PreviewAspectRatio(rawValue: defaults.string(forKey: Keys.aspectRatio) ?? "") ?? .standard4x3
        anchorPosition = WindowAnchorPosition(rawValue: defaults.string(forKey: Keys.anchorPosition) ?? "") ?? .menuBar
        notchAlignment = NotchAlignment(rawValue: defaults.string(forKey: Keys.notchAlignment) ?? "") ?? .center
        notchVerticalGap = defaults.object(forKey: Keys.notchVerticalGap) as? Double ?? 8.0
        notchHorizontalOffset = defaults.object(forKey: Keys.notchHorizontalOffset) as? Double ?? 0.0
        smartWindowAlwaysOnTop = defaults.object(forKey: Keys.smartWindowAlwaysOnTop) as? Bool ?? true
        autoHideControls = defaults.object(forKey: Keys.autoHideControls) as? Bool ?? true
        micCheckEnabled = defaults.bool(forKey: Keys.micCheckEnabled)
        notchTriggerEnabled = defaults.object(forKey: Keys.notchTriggerEnabled) as? Bool ?? true
        notchGlowEffectEnabled = defaults.object(forKey: Keys.notchGlowEffectEnabled) as? Bool ?? true
        menuBarIcon = MenuBarIconOption(rawValue: defaults.string(forKey: Keys.menuBarIcon) ?? "") ?? .mirror
        showActiveIndicatorDot = defaults.object(forKey: Keys.showActiveIndicatorDot) as? Bool ?? true
        globalHotKeyEnabled = defaults.object(forKey: Keys.globalHotKeyEnabled) as? Bool ?? true
        hotKeyCode = UInt32(defaults.object(forKey: Keys.hotKeyCode) as? Int ?? kVK_ANSI_M)
        hotKeyModifiers = UInt32(defaults.object(forKey: Keys.hotKeyModifiers) as? Int ?? (cmdKey | shiftKey))
        isSmartWindowMode = defaults.bool(forKey: Keys.isSmartWindowMode)

        if let originStr = defaults.string(forKey: Keys.savedSmartWindowOrigin) {
            savedSmartWindowOrigin = NSPointFromString(originStr)
        } else {
            savedSmartWindowOrigin = nil
        }

        let storedWidth = defaults.double(forKey: Keys.savedSmartWindowWidth)
        savedSmartWindowWidth = storedWidth > 180 ? storedWidth : 340
    }

    static func keyName(for keyCode: UInt32) -> String {
        switch Int(keyCode) {
        case kVK_ANSI_A: return "A"
        case kVK_ANSI_B: return "B"
        case kVK_ANSI_C: return "C"
        case kVK_ANSI_D: return "D"
        case kVK_ANSI_E: return "E"
        case kVK_ANSI_F: return "F"
        case kVK_ANSI_G: return "G"
        case kVK_ANSI_H: return "H"
        case kVK_ANSI_I: return "I"
        case kVK_ANSI_J: return "J"
        case kVK_ANSI_K: return "K"
        case kVK_ANSI_L: return "L"
        case kVK_ANSI_M: return "M"
        case kVK_ANSI_N: return "N"
        case kVK_ANSI_O: return "O"
        case kVK_ANSI_P: return "P"
        case kVK_ANSI_Q: return "Q"
        case kVK_ANSI_R: return "R"
        case kVK_ANSI_S: return "S"
        case kVK_ANSI_T: return "T"
        case kVK_ANSI_U: return "U"
        case kVK_ANSI_V: return "V"
        case kVK_ANSI_W: return "W"
        case kVK_ANSI_X: return "X"
        case kVK_ANSI_Y: return "Y"
        case kVK_ANSI_Z: return "Z"
        case kVK_ANSI_0: return "0"
        case kVK_ANSI_1: return "1"
        case kVK_ANSI_2: return "2"
        case kVK_ANSI_3: return "3"
        case kVK_ANSI_4: return "4"
        case kVK_ANSI_5: return "5"
        case kVK_ANSI_6: return "6"
        case kVK_ANSI_7: return "7"
        case kVK_ANSI_8: return "8"
        case kVK_ANSI_9: return "9"
        case kVK_Space: return "Space"
        case kVK_Return: return "↩"
        case kVK_Tab: return "⇥"
        default: return "Key\(keyCode)"
        }
    }
}
