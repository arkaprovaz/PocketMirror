#!/usr/bin/env swift
import AppKit
import SwiftUI

// Generates a 35-second, 1080x1920 (9:16) 30fps creator Instagram Reel
// featuring a human presenter, realistic macOS desktop UI, and live-style PocketMirror scenes.

let width = 1080
let height = 1920
let fps: Int32 = 30
let totalDuration: Double = 35.0
let totalFrames = Int(totalDuration * Double(fps))

let projectDir = URL(fileURLWithPath: CommandLine.arguments.dropFirst().first ?? FileManager.default.currentDirectoryPath)
let presenterPath = CommandLine.arguments.count > 2 ? CommandLine.arguments[2] : ""
let webcamPath = CommandLine.arguments.count > 3 ? CommandLine.arguments[3] : ""
let lifestylePath = CommandLine.arguments.count > 4 ? CommandLine.arguments[4] : ""
let wallpaperPath = CommandLine.arguments.count > 5 ? CommandLine.arguments[5] : ""
let iconPath = projectDir.appendingPathComponent("docs/images/icon.png").path

func clamp01(_ x: Double) -> Double { max(0.0, min(1.0, x)) }
func progress(_ t: Double, start: Double, end: Double) -> Double {
    guard end > start else { return t >= end ? 1.0 : 0.0 }
    return clamp01((t - start) / (end - start))
}
func easeOutCubic(_ x: Double) -> Double {
    let t = clamp01(x)
    return 1.0 - pow(1.0 - t, 3.0)
}
func easeInOutCubic(_ x: Double) -> Double {
    let t = clamp01(x)
    return t < 0.5 ? 4.0 * t * t * t : 1.0 - pow(-2.0 * t + 2.0, 3.0) / 2.0
}
func springOut(_ x: Double) -> Double {
    let t = clamp01(x)
    if t == 0 || t == 1 { return t }
    return pow(2.0, -10.0 * t) * sin((t * 10.0 - 0.75) * (2.0 * .pi / 3.0)) + 1.0
}

struct ReelAssets {
    let presenter: NSImage?
    let webcam: NSImage?
    let lifestyle: NSImage?
    let wallpaper: NSImage?
    let icon: NSImage?
}

// MARK: - Subtitles / Captions

func activeCaption(for t: Double) -> String? {
    switch t {
    case 0.3..<4.1:
        return "When your calendar is back-to-back Zoom calls all day…"
    case 4.1..<8.3:
        return "you only get 10 seconds to check if you look camera-ready."
    case 8.5..<11.6:
        return "Instead of opening Photo Booth or joining early…"
    case 11.6..<14.3:
        return "I just hover over my MacBook notch — and click."
    case 14.6..<17.3:
        return "PocketMirror pops open right under my webcam."
    case 17.3..<20.1:
        return "Check lighting, switch cameras…"
    case 20.1..<23.0:
        return "and test my mic levels without hearing any echo."
    case 23.4..<28.1:
        return "I can even preview reactions or grab a quick Polaroid snap!"
    case 28.4..<31.5:
        return "And the second I close it, my camera light shuts off."
    case 31.5..<34.85:
        return "Tiny, completely free, and right on GitHub."
    default:
        return nil
    }
}

struct CaptionPill: View {
    let text: String
    var body: some View {
        Text(text)
            .font(.system(size: 32, weight: .bold, design: .rounded))
            .foregroundStyle(.white)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 30)
            .padding(.vertical, 16)
            .background(Color.black.opacity(0.76), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .strokeBorder(.white.opacity(0.18), lineWidth: 1.2)
            )
            .shadow(color: .black.opacity(0.45), radius: 14, y: 6)
            .padding(.horizontal, 70)
    }
}

// MARK: - Realistic macOS Desktop Frame

struct RealisticMacDesktop: View {
    let wallpaper: NSImage?
    let t: Double
    let notchHovered: Bool
    let ripple: Double
    let showHint: Bool
    let mirrorOpen: Bool
    let mirrorScale: Double
    let webcam: NSImage?
    let showMicMeter: Bool
    let showCameraMenu: Bool
    let activeCameraName: String
    let reactionsTime: Double?
    let flashOpacity: Double
    let showSnapStudio: Bool
    let snapEnter: Double
    let doodleProgress: Double
    let cameraLedOn: Bool

    var body: some View {
        ZStack(alignment: .top) {
            // macOS Wallpaper
            if let wallpaper {
                Image(nsImage: wallpaper)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
                    .frame(width: 980, height: 1120)
                    .clipped()
            } else {
                LinearGradient(colors: [Color(red: 0.08, green: 0.12, blue: 0.22), Color(red: 0.15, green: 0.22, blue: 0.35)], startPoint: .topLeading, endPoint: .bottomTrailing)
            }

            // Subtle blurred background Mac app window (Calendar / Meeting prep)
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 8) {
                    Circle().fill(Color.red.opacity(0.85)).frame(width: 12, height: 12)
                    Circle().fill(Color.yellow.opacity(0.85)).frame(width: 12, height: 12)
                    Circle().fill(Color.green.opacity(0.85)).frame(width: 12, height: 12)
                    Spacer()
                    Text("Calendar — Today")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.7))
                    Spacer()
                }
                .padding(.horizontal, 18)
                .frame(height: 38)
                .background(Color.black.opacity(0.35))

                VStack(alignment: .leading, spacing: 14) {
                    calendarBlock(time: "10:00 AM", title: "Product Roadmap Sync", color: .blue, active: true)
                    calendarBlock(time: "10:30 AM", title: "Design Critique", color: .purple, active: false)
                    calendarBlock(time: "11:00 AM", title: "1:1 with Engineering", color: .teal, active: false)
                }
                .padding(22)
            }
            .frame(width: 700, height: 340)
            .background(Color(red: 0.11, green: 0.14, blue: 0.21).opacity(0.84), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(.white.opacity(0.16), lineWidth: 1))
            .shadow(color: .black.opacity(0.35), radius: 12, y: 6)
            .offset(x: -40, y: 185)
            .opacity(mirrorOpen || showSnapStudio ? 0.35 : 0.92)

            // Real macOS Menu Bar
            HStack(spacing: 16) {
                HStack(spacing: 16) {
                    Image(systemName: "apple.logo")
                        .font(.system(size: 19))
                    Text("Calendar").fontWeight(.semibold)
                    Text("File")
                    Text("Edit")
                    Text("View")
                }
                .font(.system(size: 17))
                .foregroundStyle(.white.opacity(0.92))

                Spacer()

                HStack(spacing: 14) {
                    // PocketMirror menu bar icon + green active dot
                    ZStack(alignment: .bottomTrailing) {
                        Image(systemName: "rectangle.portrait.inset.filled")
                            .font(.system(size: 18, weight: .medium))
                            .foregroundStyle(.white)
                        if cameraLedOn {
                            Circle()
                                .fill(Color.green)
                                .frame(width: 7, height: 7)
                                .offset(x: 3, y: 1)
                        }
                    }
                    Image(systemName: "wifi")
                    Image(systemName: "battery.100percent")
                    Text("10:00 AM")
                        .font(.system(size: 16, weight: .medium))
                }
                .font(.system(size: 17))
                .foregroundStyle(.white.opacity(0.92))
            }
            .padding(.horizontal, 24)
            .frame(height: 44)
            .background(Color.black.opacity(0.36))

            // MacBook Notch + Edge Glow + Dwell Hint + PocketMirror Window
            VStack(spacing: 0) {
                ZStack {
                    if notchHovered && ripple < 1.0 {
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .stroke(Color.cyan.opacity(0.9 * (1.0 - ripple)), lineWidth: 3.5)
                            .frame(width: 224 + ripple * 48, height: 44 + ripple * 20)
                    }

                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(Color.black)
                        .frame(width: 220, height: 44)
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .stroke(
                                    LinearGradient(
                                        colors: notchHovered
                                            ? [.white.opacity(0.3), .white, Color.blue, .white, .white.opacity(0.3)]
                                            : [.clear],
                                        startPoint: .leading,
                                        endPoint: .trailing
                                    ),
                                    lineWidth: 3
                                )
                                .shadow(color: notchHovered ? .blue.opacity(0.9) : .clear, radius: 10)
                        )
                        .overlay(
                            // Hardware green webcam LED next to camera lens inside notch
                            Circle()
                                .fill(cameraLedOn ? Color.green : Color(white: 0.16))
                                .frame(width: 7, height: 7)
                                .shadow(color: cameraLedOn ? .green : .clear, radius: 5)
                                .offset(x: 16)
                        )
                }

                if showHint {
                    HStack(spacing: 8) {
                        Circle().fill(Color.blue).frame(width: 8, height: 8)
                        Text("Click to open mirror")
                            .font(.system(size: 17, weight: .semibold, design: .rounded))
                            .foregroundStyle(.white)
                    }
                    .padding(.horizontal, 16)
                    .frame(height: 36)
                    .background(Color.black.opacity(0.88), in: Capsule())
                    .overlay(Capsule().strokeBorder(.white.opacity(0.24), lineWidth: 1))
                    .padding(.top, 8)
                }

                if mirrorOpen {
                    realPocketMirrorWindow
                        .scaleEffect(0.75 + 0.25 * mirrorScale, anchor: .top)
                        .opacity(mirrorScale)
                        .padding(.top, 12)
                } else if showSnapStudio {
                    snapStudioWindow
                        .scaleEffect(0.82 + 0.18 * snapEnter, anchor: .top)
                        .opacity(snapEnter)
                        .padding(.top, 18)
                }
            }

            // Realistic macOS Dock at bottom
            VStack {
                Spacer()
                HStack(spacing: 14) {
                    dockIcon(color: .blue, symbol: "face.smiling")
                    dockIcon(color: .red, symbol: "calendar")
                    dockIcon(color: .indigo, symbol: "video.fill")
                    dockIcon(color: .teal, symbol: "safari.fill")
                    dockIcon(color: .green, symbol: "message.fill")
                    Divider().frame(height: 32).background(.white.opacity(0.3))
                    dockIcon(color: .gray, symbol: "gearshape.fill")
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 10)
                .background(Color.white.opacity(0.18), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).strokeBorder(.white.opacity(0.26), lineWidth: 1))
                .padding(.bottom, 18)
            }
        }
        .frame(width: 980, height: 1120)
        .clipShape(RoundedRectangle(cornerRadius: 34, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 34, style: .continuous)
                .strokeBorder(.white.opacity(0.22), lineWidth: 2)
        )
        .shadow(color: .black.opacity(0.45), radius: 14, y: 8)
    }

    private func calendarBlock(time: String, title: String, color: Color, active: Bool) -> some View {
        HStack(spacing: 14) {
            RoundedRectangle(cornerRadius: 3)
                .fill(color)
                .frame(width: 5, height: 48)
            VStack(alignment: .leading, spacing: 4) {
                Text(time)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(color)
                Text(title)
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(.white)
            }
            Spacer()
            if active {
                Text("In 2 min")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(Color.blue, in: Capsule())
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(Color.white.opacity(active ? 0.11 : 0.05), in: RoundedRectangle(cornerRadius: 12))
    }

    private func dockIcon(color: Color, symbol: String) -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(LinearGradient(colors: [color, color.opacity(0.7)], startPoint: .top, endPoint: .bottom))
                .frame(width: 44, height: 44)
            Image(systemName: symbol)
                .font(.system(size: 21, weight: .semibold))
                .foregroundStyle(.white)
        }
    }

    private var realPocketMirrorWindow: some View {
        ZStack(alignment: .topLeading) {
            // Live Webcam Preview inside PocketMirror
            if let webcam {
                Image(nsImage: webcam)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
                    .frame(width: 760, height: 570)
                    .scaleEffect(1.02 + 0.01 * sin(t * 2.0))
                    .clipped()
            }

            // Reaction particles
            if let rt = reactionsTime {
                let emojis: [(String, Double, Double, Double)] = [
                    ("❤️", -180, 0.0, 1.05),
                    ("🎉", 120, 0.12, 1.25),
                    ("🔥", -60, 0.24, 1.15),
                    ("✨", 210, 0.36, 1.0),
                    ("👍", -240, 0.48, 1.1),
                    ("❤️", 40, 0.65, 1.2)
                ]
                ForEach(Array(emojis.enumerated()), id: \.offset) { _, item in
                    let p = clamp01((rt - item.2) / 1.5)
                    if p > 0 && p < 1 {
                        Text(item.0)
                            .font(.system(size: 52 * item.3))
                            .position(
                                x: 380 + item.1 + sin(p * 6.0) * 16,
                                y: 470 - p * 410
                            )
                            .opacity(p < 0.15 ? p / 0.15 : (1.0 - p))
                    }
                }
            }

            Color.white.opacity(flashOpacity)

            // Liquid Glass HUD
            VStack {
                HStack {
                    HStack(spacing: 10) {
                        Circle().fill(Color.green).frame(width: 11, height: 11)
                        Text(activeCameraName)
                            .font(.system(size: 20, weight: .semibold))
                            .foregroundStyle(.white)
                        Image(systemName: "chevron.down")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(.white.opacity(0.85))
                    }
                    .padding(.horizontal, 18)
                    .frame(height: 46)
                    .background(Color.black.opacity(0.45), in: Capsule())
                    .background(Color.white.opacity(0.14), in: Capsule())
                    .overlay(Capsule().strokeBorder(.white.opacity(0.35), lineWidth: 1.2))

                    Spacer()

                    Image(systemName: "gearshape.fill")
                        .font(.system(size: 19, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(width: 46, height: 46)
                        .background(Color.black.opacity(0.45), in: Circle())
                        .background(Color.white.opacity(0.14), in: Circle())
                        .overlay(Circle().strokeBorder(.white.opacity(0.35), lineWidth: 1.2))
                }
                .padding(.horizontal, 20)
                .padding(.top, 18)

                Spacer()

                HStack {
                    HStack(spacing: 10) {
                        Image(systemName: "mic.fill")
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundStyle(showMicMeter ? .green : .white.opacity(0.85))
                        Text("Mic")
                            .font(.system(size: 20, weight: .medium))
                            .foregroundStyle(.white)
                        if showMicMeter {
                            HStack(spacing: 3.5) {
                                ForEach(0..<8, id: \.self) { i in
                                    let lvl = 0.45 + 0.45 * abs(sin(t * 9.0 + Double(i) * 0.4))
                                    let lit = lvl >= Double(i + 1) / 8.0
                                    RoundedRectangle(cornerRadius: 2)
                                        .fill(lit ? (i >= 6 ? Color.yellow : Color.green) : Color.white.opacity(0.28))
                                        .frame(width: 7, height: 14)
                                }
                            }
                            Image(systemName: "chevron.down")
                                .font(.system(size: 14, weight: .bold))
                                .foregroundStyle(.white.opacity(0.85))
                        }
                    }
                    .padding(.horizontal, 18)
                    .frame(height: 46)
                    .background(Color.black.opacity(0.45), in: Capsule())
                    .background(Color.white.opacity(0.14), in: Capsule())
                    .overlay(Capsule().strokeBorder(.white.opacity(0.35), lineWidth: 1.2))

                    Spacer()

                    HStack(spacing: 10) {
                        Image(systemName: "hands.sparkles.fill")
                            .font(.system(size: 19, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(width: 46, height: 46)
                            .background((reactionsTime != nil ? Color.blue : Color.black).opacity(0.55), in: Circle())
                            .overlay(Circle().strokeBorder(.white.opacity(0.35), lineWidth: 1.2))

                        HStack(spacing: 8) {
                            Image(systemName: "camera.fill").font(.system(size: 18, weight: .semibold))
                            Text("Snap").font(.system(size: 20, weight: .semibold))
                        }
                        .foregroundStyle(.white)
                        .padding(.horizontal, 18)
                        .frame(height: 46)
                        .background(Color.black.opacity(0.45), in: Capsule())
                        .background(Color.white.opacity(0.14), in: Capsule())
                        .overlay(Capsule().strokeBorder(.white.opacity(0.35), lineWidth: 1.2))
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 18)
            }

            // Simulated open Camera Dropdown Menu
            if showCameraMenu {
                VStack(alignment: .leading, spacing: 6) {
                    menuRow("FaceTime HD Camera", selected: activeCameraName == "FaceTime HD Camera")
                    menuRow("iPhone Continuity Camera", selected: activeCameraName == "iPhone Continuity Camera")
                    menuRow("Elgato Facecam", selected: false)
                }
                .padding(10)
                .frame(width: 320)
                .background(Color(red: 0.14, green: 0.16, blue: 0.22).opacity(0.96), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(.white.opacity(0.22), lineWidth: 1))
                .shadow(color: .black.opacity(0.45), radius: 18, y: 8)
                .offset(x: 20, y: 72)
            }
        }
        .frame(width: 760, height: 570)
        .clipShape(RoundedRectangle(cornerRadius: 34, style: .continuous))
        .shadow(color: .black.opacity(0.45), radius: 14, y: 8)
    }

    private func menuRow(_ title: String, selected: Bool) -> some View {
        HStack {
            Image(systemName: selected ? "checkmark" : "")
                .font(.system(size: 14, weight: .bold))
                .frame(width: 18)
            Text(title)
                .font(.system(size: 17, weight: .medium))
            Spacer()
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(selected ? Color.blue.opacity(0.75) : .clear, in: RoundedRectangle(cornerRadius: 8))
    }

    private var snapStudioWindow: some View {
        VStack(spacing: 18) {
            HStack {
                Label("Snap Studio", systemImage: "camera.viewfinder")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(.white)
                Spacer()
                Text("Polaroid Frame")
                    .font(.system(size: 15))
                    .foregroundStyle(.white.opacity(0.75))
            }

            VStack(spacing: 16) {
                ZStack {
                    if let webcam {
                        Image(nsImage: webcam)
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                            .frame(width: 480, height: 340)
                            .clipped()
                    }
                    Path { p in
                        p.move(to: CGPoint(x: 70, y: 85))
                        p.addQuadCurve(to: CGPoint(x: 135, y: 50), control: CGPoint(x: 96, y: 42))
                        p.move(to: CGPoint(x: 380, y: 75))
                        p.addLine(to: CGPoint(x: 425, y: 48))
                        p.move(to: CGPoint(x: 392, y: 105))
                        p.addLine(to: CGPoint(x: 440, y: 92))
                    }
                    .trim(from: 0, to: doodleProgress)
                    .stroke(Color(red: 1.0, green: 0.82, blue: 0.25), style: StrokeStyle(lineWidth: 8, lineCap: .round))
                }
                .frame(width: 480, height: 340)
                .clipShape(RoundedRectangle(cornerRadius: 6))

                Text("Ready for 11am sync!")
                    .font(.system(size: 24, weight: .semibold, design: .rounded))
                    .foregroundStyle(.black.opacity(0.82))
                    .padding(.bottom, 6)
            }
            .padding(20)
            .background(RoundedRectangle(cornerRadius: 12).fill(Color(red: 0.98, green: 0.97, blue: 0.95)))
            .shadow(color: .black.opacity(0.35), radius: 20, y: 10)
            .rotationEffect(.degrees(-1.8))

            HStack(spacing: 12) {
                ForEach([Color.red, Color.yellow, Color.green, Color.blue, Color.white], id: \.self) { c in
                    Circle().fill(c).frame(width: 24, height: 24)
                        .overlay(Circle().strokeBorder(.white.opacity(0.75), lineWidth: 1.5))
                }
                Spacer()
                Text("Copy Image")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .background(Color.white.opacity(0.16), in: RoundedRectangle(cornerRadius: 8))
                Text("Save PNG…")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .background(Color.blue, in: RoundedRectangle(cornerRadius: 8))
            }
        }
        .padding(24)
        .frame(width: 580)
        .background(Color(red: 0.13, green: 0.15, blue: 0.20).opacity(0.95), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(.white.opacity(0.22), lineWidth: 1.2))
        .shadow(color: .black.opacity(0.4), radius: 12, y: 6)
    }
}

// MARK: - Main Reel Frame Composition

struct CreatorReelFrameView: View {
    let t: Double
    let assets: ReelAssets

    var body: some View {
        ZStack {
            Color(red: 0.05, green: 0.07, blue: 0.12)

            if t < 8.4 {
                scene1PresenterHook(t: t)
            } else if t < 28.2 {
                scene2to4DesktopAndPresenter(t: t)
            } else {
                scene5ClosingLifestyle(t: t)
            }

            // Captions (placed safely above Instagram's bottom UI)
            if let caption = activeCaption(for: t) {
                VStack {
                    Spacer()
                    CaptionPill(text: caption)
                        .padding(.bottom, 250)
                }
            }
        }
        .frame(width: CGFloat(width), height: CGFloat(height))
    }

    // Scene 1: Full-screen human presenter + back-to-back calendar notifications
    @ViewBuilder
    private func scene1PresenterHook(t: Double) -> some View {
        let zoom = 1.0 + 0.055 * (t / 8.4)
        let n1 = springOut(progress(t, start: 0.5, end: 1.3))
        let n2 = springOut(progress(t, start: 1.4, end: 2.2))
        let n3 = springOut(progress(t, start: 2.3, end: 3.1))
        let fadeOut = 1.0 - easeInOutCubic(progress(t, start: 8.0, end: 8.4))

        ZStack {
            if let presenter = assets.presenter {
                Image(nsImage: presenter)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
                    .frame(width: CGFloat(width), height: CGFloat(height))
                    .scaleEffect(zoom)
                    .clipped()
            }

            // Subtle dark gradient top/bottom for crisp readability
            LinearGradient(
                colors: [.black.opacity(0.55), .clear, .clear, .black.opacity(0.68)],
                startPoint: .top,
                endPoint: .bottom
            )

            // Top macOS Calendar notifications showing back-to-back calls
            VStack(spacing: 12) {
                calendarToast(title: "Product Roadmap Sync", subtitle: "Zoom • Starting in 10s", iconColor: .blue)
                    .offset(y: (1.0 - n1) * -40)
                    .opacity(n1)
                calendarToast(title: "Design Critique", subtitle: "Google Meet • 10:30 AM", iconColor: .purple)
                    .offset(y: (1.0 - n2) * -40)
                    .opacity(n2)
                calendarToast(title: "1:1 with Engineering", subtitle: "Teams • 11:00 AM", iconColor: .teal)
                    .offset(y: (1.0 - n3) * -40)
                    .opacity(n3)
                Spacer()
            }
            .padding(.top, 160)
            .padding(.horizontal, 90)
        }
        .opacity(fadeOut)
    }

    private func calendarToast(title: String, subtitle: String, iconColor: Color) -> some View {
        HStack(spacing: 16) {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(iconColor.opacity(0.26))
                .frame(width: 52, height: 52)
                .overlay(Image(systemName: "video.fill").font(.system(size: 22)).foregroundStyle(iconColor))

            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.system(size: 23, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                Text(subtitle)
                    .font(.system(size: 19, weight: .medium, design: .rounded))
                    .foregroundStyle(.white.opacity(0.76))
            }
            Spacer()
            Text("now")
                .font(.system(size: 17, weight: .medium))
                .foregroundStyle(.white.opacity(0.55))
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 14)
        .background(Color.black.opacity(0.72), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(.white.opacity(0.2), lineWidth: 1))
        .shadow(color: .black.opacity(0.4), radius: 16, y: 6)
    }

    // Scenes 2–4: Real Mac Desktop + PiP Human Host speaking
    @ViewBuilder
    private func scene2to4DesktopAndPresenter(t: Double) -> some View {
        let enter = easeOutCubic(progress(t, start: 8.4, end: 8.9))
        let fadeOut = 1.0 - easeInOutCubic(progress(t, start: 27.8, end: 28.2))

        // Timeline markers inside 8.4 .. 28.2:
        let cursorT = easeInOutCubic(progress(t, start: 9.6, end: 11.1))
        let notchHovered = t >= 11.0 && t < 13.7
        let ripple = clamp01((t - 11.0) / 0.95)
        let showHint = t >= 12.1 && t < 13.45
        let clickPop = t >= 13.35 && t < 13.6
        let mirrorOpen = t >= 13.5 && t < 25.55
        let mirrorScale = springOut(progress(t, start: 13.5, end: 14.3))
        let showCameraMenu = t >= 18.1 && t < 19.8
        let switchedCam = t >= 19.3
        let showMicMeter = t >= 20.1
        let reactionsTime: Double? = (t >= 23.4 && t < 25.55) ? (t - 23.4) : nil
        let flashOpacity = (t >= 25.45 && t < 25.75) ? (1.0 - abs(t - 25.6) / 0.15) * 0.92 : 0.0
        let showSnapStudio = t >= 25.55
        let snapEnter = springOut(progress(t, start: 25.55, end: 26.2))
        let doodleProgress = clamp01((t - 26.2) / 1.1)

        ZStack {
            // Soft ambient glow behind the Mac screen
            LinearGradient(
                colors: [
                    Color(red: 0.06, green: 0.08, blue: 0.14),
                    Color(red: 0.10, green: 0.14, blue: 0.24),
                    Color(red: 0.06, green: 0.08, blue: 0.15)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            VStack(spacing: 24) {
                // Header tag
                HStack(spacing: 12) {
                    if let icon = assets.icon {
                        Image(nsImage: icon).resizable().frame(width: 40, height: 40)
                    }
                    Text("PocketMirror on macOS")
                        .font(.system(size: 30, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                }
                .padding(.top, 120)

                ZStack {
                    RealisticMacDesktop(
                        wallpaper: assets.wallpaper,
                        t: t,
                        notchHovered: notchHovered,
                        ripple: ripple,
                        showHint: showHint,
                        mirrorOpen: mirrorOpen,
                        mirrorScale: mirrorScale,
                        webcam: assets.webcam,
                        showMicMeter: showMicMeter,
                        showCameraMenu: showCameraMenu,
                        activeCameraName: switchedCam ? "iPhone Continuity Camera" : "FaceTime HD Camera",
                        reactionsTime: reactionsTime,
                        flashOpacity: max(0, flashOpacity),
                        showSnapStudio: showSnapStudio,
                        snapEnter: snapEnter,
                        doodleProgress: doodleProgress,
                        cameraLedOn: mirrorOpen
                    )

                    // Animated cursor gliding up to the notch
                    if t < 14.3 {
                        Image(systemName: "cursorarrow")
                            .font(.system(size: 40, weight: .bold))
                            .foregroundStyle(.white)
                            .shadow(color: .black.opacity(0.65), radius: 6, y: 3)
                            .scaleEffect(clickPop ? 0.8 : 1.0)
                            .offset(
                                x: (1.0 - cursorT) * 190,
                                y: -220 - cursorT * 316
                            )
                            .opacity(1.0 - easeOutCubic(progress(t, start: 13.7, end: 14.3)))
                    }

                    // Human presenter PiP bubble in bottom-right of Mac frame
                    VStack {
                        Spacer()
                        HStack {
                            Spacer()
                            if let presenter = assets.presenter {
                                ZStack {
                                    Image(nsImage: presenter)
                                        .resizable()
                                        .aspectRatio(contentMode: .fill)
                                        .frame(width: 210, height: 270)
                                        .scaleEffect(1.18 + 0.015 * sin(t * 6.0), anchor: .top)
                                        .clipped()
                                        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 28, style: .continuous)
                                                .strokeBorder(
                                                    LinearGradient(colors: [.white.opacity(0.85), .blue.opacity(0.85)], startPoint: .topLeading, endPoint: .bottomTrailing),
                                                    lineWidth: 3.5
                                                )
                                        )
                                        .shadow(color: .black.opacity(0.55), radius: 18, y: 8)
                                }
                            }
                        }
                        .padding(.trailing, 34)
                        .padding(.bottom, 92)
                    }
                    .frame(width: 980, height: 1120)
                }

                Spacer()
            }
        }
        .opacity(enter * fadeOut)
    }

    // Scene 5: Relieved lifestyle shot + Camera LED OFF badge + Final GitHub CTA
    @ViewBuilder
    private func scene5ClosingLifestyle(t: Double) -> some View {
        let enter = easeOutCubic(progress(t, start: 28.2, end: 28.7))
        let ctaProgress = easeInOutCubic(progress(t, start: 31.6, end: 32.3))
        let zoom = 1.0 + 0.06 * ((t - 28.2) / 6.8)

        ZStack {
            if let lifestyle = assets.lifestyle {
                Image(nsImage: lifestyle)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
                    .frame(width: CGFloat(width), height: CGFloat(height))
                    .scaleEffect(zoom)
                    .clipped()
            }

            Color.black.opacity(0.28 + ctaProgress * 0.44)

            // Camera LED OFF privacy indicator
            if ctaProgress < 0.85 {
                VStack {
                    HStack(spacing: 12) {
                        Circle()
                            .fill(Color.gray.opacity(0.7))
                            .frame(width: 14, height: 14)
                        Text("Camera LED: OFF")
                            .font(.system(size: 25, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                        Image(systemName: "lock.shield.fill")
                            .font(.system(size: 22))
                            .foregroundStyle(.green)
                    }
                    .padding(.horizontal, 26)
                    .padding(.vertical, 14)
                    .background(Color.black.opacity(0.75), in: Capsule())
                    .overlay(Capsule().strokeBorder(.white.opacity(0.22), lineWidth: 1.2))
                    .padding(.top, 180)
                    Spacer()
                }
                .opacity(1.0 - ctaProgress)
            }

            // Final CTA overlay
            if ctaProgress > 0.02 {
                VStack(spacing: 32) {
                    if let icon = assets.icon {
                        Image(nsImage: icon)
                            .resizable()
                            .frame(width: 220, height: 220)
                            .shadow(color: .blue.opacity(0.55), radius: 36, y: 14)
                    }

                    VStack(spacing: 14) {
                        Text("PocketMirror")
                            .font(.system(size: 68, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                        Text("100% Free • Every Pro Feature Included")
                            .font(.system(size: 32, weight: .semibold, design: .rounded))
                            .foregroundStyle(.white.opacity(0.88))
                    }

                    Text("github.com/arkaprovaz/PocketMirror")
                        .font(.system(size: 30, weight: .bold, design: .monospaced))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 34)
                        .padding(.vertical, 18)
                        .background(
                            LinearGradient(colors: [Color.blue, Color.indigo], startPoint: .leading, endPoint: .trailing),
                            in: Capsule()
                        )
                        .shadow(color: .blue.opacity(0.4), radius: 18, y: 6)
                }
                .opacity(ctaProgress)
                .scaleEffect(0.9 + 0.1 * ctaProgress)
                .offset(y: -80)
            }
        }
        .opacity(enter)
    }
}

// MARK: - Raw BGRA Frame Export (piped to ffmpeg)

func renderFrameBytes(from cgImage: CGImage, buffer: inout [UInt8]) -> Bool {
    let bytesPerRow = width * 4
    let expectedSize = bytesPerRow * height
    if buffer.count != expectedSize {
        buffer = [UInt8](repeating: 0, count: expectedSize)
    }
    return buffer.withUnsafeMutableBytes { rawPtr -> Bool in
        guard let base = rawPtr.baseAddress,
              let ctx = CGContext(
                data: base,
                width: width,
                height: height,
                bitsPerComponent: 8,
                bytesPerRow: bytesPerRow,
                space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGBitmapInfo.byteOrder32Little.rawValue | CGImageAlphaInfo.premultipliedFirst.rawValue
              ) else {
            return false
        }
        ctx.clear(CGRect(x: 0, y: 0, width: width, height: height))
        ctx.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))
        return true
    }
}

func loadResizedImage(_ path: String, maxSize: NSSize) -> NSImage? {
    guard let src = NSImage(contentsOfFile: path),
          let cg = src.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
        return nil
    }
    let srcW = CGFloat(cg.width)
    let srcH = CGFloat(cg.height)
    let scale = max(maxSize.width / srcW, maxSize.height / srcH)
    let targetW = Int((srcW * scale).rounded())
    let targetH = Int((srcH * scale).rounded())
    guard let ctx = CGContext(
        data: nil,
        width: targetW,
        height: targetH,
        bitsPerComponent: 8,
        bytesPerRow: 0,
        space: CGColorSpaceCreateDeviceRGB(),
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ) else { return src }
    ctx.interpolationQuality = .high
    ctx.draw(cg, in: CGRect(x: 0, y: 0, width: targetW, height: targetH))
    guard let outCG = ctx.makeImage() else { return src }
    return NSImage(cgImage: outCG, size: NSSize(width: targetW, height: targetH))
}

MainActor.assumeIsolated {
    _ = NSApplication.shared
    let assets = ReelAssets(
        presenter: loadResizedImage(presenterPath, maxSize: NSSize(width: 1140, height: 2020)),
        webcam: loadResizedImage(webcamPath, maxSize: NSSize(width: 800, height: 600)),
        lifestyle: loadResizedImage(lifestylePath, maxSize: NSSize(width: 1140, height: 2020)),
        wallpaper: loadResizedImage(wallpaperPath, maxSize: NSSize(width: 1000, height: 1140)),
        icon: NSImage(contentsOfFile: iconPath)
    )
    let stdout = FileHandle.standardOutput
    var frameBytes: [UInt8] = []

    fputs("Rendering \(totalFrames) frames at \(width)x\(height) @ \(fps)fps...\n", stderr)

    for frame in 0..<totalFrames {
        autoreleasepool {
            let t = Double(frame) / Double(fps)
            let view = CreatorReelFrameView(t: t, assets: assets)
            let renderer = ImageRenderer(content: view)
            renderer.scale = 1.0
            if let cgImg = renderer.cgImage, renderFrameBytes(from: cgImg, buffer: &frameBytes) {
                frameBytes.withUnsafeBytes { rawPtr in
                    let data = Data(bytesNoCopy: UnsafeMutableRawPointer(mutating: rawPtr.baseAddress!), count: rawPtr.count, deallocator: .none)
                    stdout.write(data)
                }
            }
        }
        if frame % 150 == 0 {
            fputs("  frame \(frame)/\(totalFrames)\n", stderr)
        }
    }
    fputs("Finished writing raw frames.\n", stderr)
}
