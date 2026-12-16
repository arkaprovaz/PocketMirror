#!/usr/bin/env swift
import AppKit
import AVFoundation
import CoreVideo
import SwiftUI

// Generates a 24-second, 1080x1920 (9:16) 30fps Instagram Reel showcasing PocketMirror.

let width = 1080
let height = 1920
let fps: Int32 = 30
let totalDuration: Double = 24.0
let totalFrames = Int(totalDuration * Double(fps))

let projectDir = URL(fileURLWithPath: CommandLine.arguments.dropFirst().first ?? FileManager.default.currentDirectoryPath)
let silentVideoURL = projectDir.appendingPathComponent("docs/PocketMirror-Reel-silent.mp4")
let finalVideoURL = projectDir.appendingPathComponent("docs/PocketMirror-Reel.mp4")
let iconPath = projectDir.appendingPathComponent("docs/images/icon.png").path

// MARK: - Math & Easing Helpers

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

// MARK: - Reusable UI Components for Reel

struct ReelGlassPill<Content: View>: View {
    @ViewBuilder let content: () -> Content
    var body: some View {
        content()
            .background(Color.black.opacity(0.45), in: Capsule(style: .continuous))
            .background(Color.white.opacity(0.14), in: Capsule(style: .continuous))
            .overlay(
                Capsule(style: .continuous)
                    .strokeBorder(
                        LinearGradient(
                            colors: [.white.opacity(0.45), .white.opacity(0.12)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1.5
                    )
            )
    }
}

struct ReelGlassCircle: View {
    let systemName: String
    var tint: Color = .clear
    var size: CGFloat = 56

    var body: some View {
        ZStack {
            Circle().fill(Color.black.opacity(0.45))
            Circle().fill(tint == .clear ? Color.white.opacity(0.14) : tint.opacity(0.45))
            Circle().strokeBorder(
                LinearGradient(colors: [.white.opacity(0.5), .white.opacity(0.14)], startPoint: .topLeading, endPoint: .bottomTrailing),
                lineWidth: 1.5
            )
            Image(systemName: systemName)
                .font(.system(size: size * 0.42, weight: .semibold))
                .foregroundStyle(.white)
        }
        .frame(width: size, height: size)
    }
}

struct MockPersonPortrait: View {
    let t: Double
    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(red: 0.24, green: 0.30, blue: 0.44),
                    Color(red: 0.14, green: 0.18, blue: 0.28)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            // Subtle warm studio rim light
            Circle()
                .fill(RadialGradient(colors: [Color.cyan.opacity(0.22), .clear], center: .center, startRadius: 10, endRadius: 280))
                .frame(width: 520, height: 520)
                .offset(x: -140, y: -120)

            // Subtle animated head/shoulders silhouette
            let bob = sin(t * 2.1) * 5.0
            VStack(spacing: 20) {
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [Color.white.opacity(0.24), Color.white.opacity(0.12)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .frame(width: 155, height: 155)
                RoundedRectangle(cornerRadius: 85, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [Color.white.opacity(0.20), Color.white.opacity(0.09)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .frame(width: 310, height: 185)
            }
            .offset(y: 75 + bob)
        }
    }
}

struct PocketMirrorWindowCard: View {
    let t: Double
    let showHUD: Bool
    let hudOpacity: Double
    let showMicMeter: Bool
    let cameraName: String
    let reactionsTime: Double? // nil if inactive, else local elapsed time
    let flashOpacity: Double

    var body: some View {
        ZStack {
            MockPersonPortrait(t: t)

            // Floating reaction emojis during Reactions scene
            if let rt = reactionsTime {
                let emojis: [(String, Double, Double, Double)] = [
                    ("❤️", -180, 0.0, 1.1),
                    ("🎉", 120, 0.15, 1.3),
                    ("🔥", -60, 0.3, 1.2),
                    ("✨", 210, 0.4, 1.0),
                    ("👍", -240, 0.5, 1.15),
                    ("❤️", 30, 0.7, 1.25),
                    ("🎉", -130, 0.9, 1.1),
                    ("✨", 170, 1.1, 1.2)
                ]
                ForEach(Array(emojis.enumerated()), id: \.offset) { _, item in
                    let p = clamp01((rt - item.2) / 1.8)
                    if p > 0 && p < 1 {
                        Text(item.0)
                            .font(.system(size: 56 * item.3))
                            .offset(
                                x: item.1 + sin(p * 6.0) * 18,
                                y: 210 - p * 460
                            )
                            .opacity(p < 0.15 ? p / 0.15 : (1.0 - p))
                            .scaleEffect(0.6 + p * 0.6)
                    }
                }
            }

            Color.white.opacity(flashOpacity)

            if showHUD {
                VStack {
                    // Top bar
                    HStack {
                        ReelGlassPill {
                            HStack(spacing: 12) {
                                Circle().fill(Color.green).frame(width: 12, height: 12)
                                Text(cameraName)
                                    .font(.system(size: 22, weight: .semibold))
                                    .foregroundStyle(.white)
                                Image(systemName: "chevron.down")
                                    .font(.system(size: 16, weight: .bold))
                                    .foregroundStyle(.white.opacity(0.85))
                            }
                            .padding(.horizontal, 20)
                            .frame(height: 54)
                        }
                        Spacer()
                        ReelGlassCircle(systemName: "gearshape.fill", size: 54)
                    }
                    .padding(.horizontal, 24)
                    .padding(.top, 22)

                    Spacer()

                    // Bottom bar
                    HStack {
                        ReelGlassPill {
                            HStack(spacing: 12) {
                                Image(systemName: "mic.fill")
                                    .font(.system(size: 21, weight: .semibold))
                                    .foregroundStyle(showMicMeter ? Color.green : Color.white.opacity(0.8))
                                Text("Mic")
                                    .font(.system(size: 22, weight: .medium))
                                    .foregroundStyle(.white)
                                if showMicMeter {
                                    HStack(spacing: 4) {
                                        ForEach(0..<8, id: \.self) { i in
                                            let lvl = 0.45 + 0.42 * abs(sin(t * 7.5 + Double(i) * 0.35))
                                            let lit = lvl >= Double(i + 1) / 8.0
                                            RoundedRectangle(cornerRadius: 3)
                                                .fill(lit ? (i >= 6 ? Color.yellow : Color.green) : Color.white.opacity(0.25))
                                                .frame(width: 8, height: 16)
                                        }
                                    }
                                    Image(systemName: "chevron.down")
                                        .font(.system(size: 16, weight: .bold))
                                        .foregroundStyle(.white.opacity(0.85))
                                }
                            }
                            .padding(.horizontal, 20)
                            .frame(height: 54)
                        }

                        Spacer()

                        HStack(spacing: 12) {
                            ReelGlassCircle(
                                systemName: "hands.sparkles.fill",
                                tint: reactionsTime != nil ? .blue : .clear,
                                size: 54
                            )
                            ReelGlassPill {
                                HStack(spacing: 10) {
                                    Image(systemName: "camera.fill")
                                        .font(.system(size: 20, weight: .semibold))
                                    Text("Snap")
                                        .font(.system(size: 22, weight: .semibold))
                                }
                                .foregroundStyle(.white)
                                .padding(.horizontal, 22)
                                .frame(height: 54)
                            }
                        }
                    }
                    .padding(.horizontal, 24)
                    .padding(.bottom, 22)
                }
                .opacity(hudOpacity)
            }
        }
        .frame(width: 780, height: 585)
        .clipShape(RoundedRectangle(cornerRadius: 42, style: .continuous))
        .shadow(color: .black.opacity(0.55), radius: 44, y: 20)
    }
}

struct ReelFrameView: View {
    let t: Double
    let iconImage: NSImage?

    var body: some View {
        ZStack {
            // Animated ambient dark gradient background
            LinearGradient(
                colors: [
                    Color(red: 0.05, green: 0.07, blue: 0.13),
                    Color(red: 0.09, green: 0.12, blue: 0.22),
                    Color(red: 0.05, green: 0.07, blue: 0.14)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            // Subtle drifting accent aura
            Circle()
                .fill(RadialGradient(colors: [Color.blue.opacity(0.24), .clear], center: .center, startRadius: 20, endRadius: 520))
                .frame(width: 960, height: 960)
                .offset(x: sin(t * 0.45) * 180, y: -380 + cos(t * 0.35) * 120)

            Circle()
                .fill(RadialGradient(colors: [Color.purple.opacity(0.18), .clear], center: .center, startRadius: 20, endRadius: 460))
                .frame(width: 820, height: 820)
                .offset(x: cos(t * 0.4) * 200, y: 420 + sin(t * 0.3) * 110)

            // Scene router
            if t < 3.6 {
                scene1Hook(localT: t)
            } else if t < 8.6 {
                scene2NotchTrigger(localT: t - 3.6)
            } else if t < 13.6 {
                scene3MirrorAndMic(localT: t - 8.6)
            } else if t < 18.0 {
                scene4ReactionsAndSnap(localT: t - 13.6)
            } else if t < 21.0 {
                scene5SettingsAndPrivacy(localT: t - 18.0)
            } else {
                scene6CTA(localT: t - 21.0)
            }

            // Subtle top watermark pill (inside IG safe zone)
            VStack {
                HStack(spacing: 10) {
                    if let iconImage {
                        Image(nsImage: iconImage)
                            .resizable()
                            .frame(width: 34, height: 34)
                    }
                    Text("PocketMirror for macOS")
                        .font(.system(size: 24, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white.opacity(0.78))
                }
                .padding(.top, 145)
                Spacer()
            }
        }
        .frame(width: CGFloat(width), height: CGFloat(height))
    }

    // MARK: Scene 1 (0 - 3.6s): Hook
    @ViewBuilder
    private func scene1Hook(localT: Double) -> some View {
        let iconScale = springOut(progress(localT, start: 0.0, end: 0.9))
        let line1 = easeOutCubic(progress(localT, start: 0.25, end: 0.85))
        let line2 = easeOutCubic(progress(localT, start: 1.25, end: 1.95))
        let badge = easeOutCubic(progress(localT, start: 2.15, end: 2.7))
        let fadeOut = 1.0 - easeInOutCubic(progress(localT, start: 3.15, end: 3.6))

        VStack(spacing: 42) {
            if let iconImage {
                Image(nsImage: iconImage)
                    .resizable()
                    .frame(width: 240, height: 240)
                    .scaleEffect(0.65 + 0.35 * iconScale)
                    .shadow(color: Color.blue.opacity(0.45), radius: 36, y: 14)
            }

            VStack(spacing: 22) {
                Text("Joining a call in 10 seconds?")
                    .font(.system(size: 56, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .multilineTextAlignment(.center)
                    .opacity(line1)
                    .offset(y: (1.0 - line1) * 26)

                Text("Stop opening Photo Booth\njust to check your camera.")
                    .font(.system(size: 40, weight: .medium, design: .rounded))
                    .foregroundStyle(.white.opacity(0.76))
                    .multilineTextAlignment(.center)
                    .lineSpacing(6)
                    .opacity(line2)
                    .offset(y: (1.0 - line2) * 26)
            }
            .padding(.horizontal, 80)

            Text("Meet PocketMirror — 100% Free")
                .font(.system(size: 30, weight: .semibold, design: .rounded))
                .foregroundStyle(.white)
                .padding(.horizontal, 34)
                .padding(.vertical, 16)
                .background(
                    LinearGradient(colors: [Color.blue, Color.indigo], startPoint: .leading, endPoint: .trailing),
                    in: Capsule()
                )
                .opacity(badge)
                .scaleEffect(0.9 + 0.1 * badge)
        }
        .opacity(fadeOut)
    }

    // MARK: Scene 2 (3.6 - 8.6s): Notch Glow + Dwell Hint + Click to Open
    @ViewBuilder
    private func scene2NotchTrigger(localT: Double) -> some View {
        let enter = easeOutCubic(progress(localT, start: 0.0, end: 0.5))
        let cursorMove = easeInOutCubic(progress(localT, start: 0.4, end: 1.2))
        let isHovered = localT >= 1.15
        let ripple = clamp01((localT - 1.15) / 0.9)
        let showHint = localT >= 2.15 && localT < 3.15
        let clickPop = localT >= 3.1 && localT < 3.35
        let mirrorOpen = springOut(progress(localT, start: 3.15, end: 4.1))
        let fadeOut = 1.0 - easeInOutCubic(progress(localT, start: 4.55, end: 5.0))

        VStack(spacing: 48) {
            VStack(spacing: 14) {
                Text("1. Hover the Notch")
                    .font(.system(size: 54, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                Text("Edge lights up, reveals hint, clicks open below webcam.")
                    .font(.system(size: 32, weight: .medium, design: .rounded))
                    .foregroundStyle(.white.opacity(0.74))
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 70)
            }

            // Simulated MacBook Screen Frame
            ZStack(alignment: .top) {
                RoundedRectangle(cornerRadius: 34, style: .continuous)
                    .fill(Color(red: 0.11, green: 0.14, blue: 0.22))
                    .overlay(
                        RoundedRectangle(cornerRadius: 34, style: .continuous)
                            .strokeBorder(.white.opacity(0.18), lineWidth: 2)
                    )

                // Menu bar strip
                HStack {
                    Text("Finder   File   Edit")
                        .font(.system(size: 20, weight: .medium))
                        .foregroundStyle(.white.opacity(0.75))
                    Spacer()
                    Image(systemName: "rectangle.portrait.inset.filled")
                        .font(.system(size: 20))
                        .foregroundStyle(.white.opacity(0.9))
                    Image(systemName: "wifi")
                        .font(.system(size: 20))
                        .foregroundStyle(.white.opacity(0.8))
                }
                .padding(.horizontal, 36)
                .padding(.top, 18)

                // Hardware Notch + Ripple + Hint
                VStack(spacing: 10) {
                    ZStack {
                        if isHovered && ripple < 1.0 {
                            RoundedRectangle(cornerRadius: 18, style: .continuous)
                                .stroke(Color.blue.opacity(0.9 * (1.0 - ripple)), lineWidth: 4)
                                .frame(width: 260 + ripple * 54, height: 54 + ripple * 24)
                        }

                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .fill(Color.black)
                            .frame(width: 260, height: 54)
                            .overlay(
                                RoundedRectangle(cornerRadius: 18, style: .continuous)
                                    .stroke(
                                        LinearGradient(
                                            colors: isHovered
                                                ? [.white.opacity(0.3), .white, Color.blue, .white, .white.opacity(0.3)]
                                                : [.clear],
                                            startPoint: .leading,
                                            endPoint: .trailing
                                        ),
                                        lineWidth: 3.5
                                    )
                                    .shadow(color: isHovered ? .blue.opacity(0.9) : .clear, radius: 12)
                            )
                    }

                    if showHint {
                        HStack(spacing: 10) {
                            Circle().fill(Color.blue).frame(width: 10, height: 10)
                            Text("Click to open mirror")
                                .font(.system(size: 21, weight: .semibold, design: .rounded))
                                .foregroundStyle(.white)
                        }
                        .padding(.horizontal, 20)
                        .frame(height: 44)
                        .background(Color.black.opacity(0.88), in: Capsule())
                        .overlay(Capsule().strokeBorder(.white.opacity(0.25), lineWidth: 1))
                    }

                    if localT >= 3.15 {
                        PocketMirrorWindowCard(
                            t: t,
                            showHUD: true,
                            hudOpacity: 1.0,
                            showMicMeter: false,
                            cameraName: "FaceTime HD Camera",
                            reactionsTime: nil,
                            flashOpacity: 0
                        )
                        .scaleEffect(0.76 * (0.4 + 0.6 * mirrorOpen), anchor: .top)
                        .opacity(mirrorOpen)
                        .padding(.top, 6)
                    }
                }

                // Animated Cursor
                Image(systemName: "cursorarrow")
                    .font(.system(size: 40, weight: .bold))
                    .foregroundStyle(.white)
                    .shadow(color: .black.opacity(0.6), radius: 6, y: 3)
                    .scaleEffect(clickPop ? 0.82 : 1.0)
                    .offset(
                        x: (1.0 - cursorMove) * 190,
                        y: 230 - cursorMove * 204
                    )
            }
            .frame(width: 920, height: 740)
            .clipped()

            Text("Works on non-notch MacBooks too (top camera hot edge)")
                .font(.system(size: 26, weight: .medium, design: .rounded))
                .foregroundStyle(.white.opacity(0.68))
        }
        .opacity(enter * fadeOut)
    }

    // MARK: Scene 3 (8.6 - 13.6s): Liquid Glass, Mic Check, Camera Switch, Auto-Hide
    @ViewBuilder
    private func scene3MirrorAndMic(localT: Double) -> some View {
        let enter = easeOutCubic(progress(localT, start: 0.0, end: 0.5))
        let hudAlpha = localT < 3.5 ? 1.0 : (localT < 4.2 ? 1.0 - (localT - 3.5) / 0.7 : 0.0)
        let cameraSwitch = localT >= 2.2
        let fadeOut = 1.0 - easeInOutCubic(progress(localT, start: 4.55, end: 5.0))

        VStack(spacing: 48) {
            VStack(spacing: 14) {
                Text("2. Instant Camera & Mic Check")
                    .font(.system(size: 52, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .multilineTextAlignment(.center)
                Text("Switch cameras, verify live mic levels without echo, & auto-hide controls.")
                    .font(.system(size: 32, weight: .medium, design: .rounded))
                    .foregroundStyle(.white.opacity(0.74))
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 75)
            }

            PocketMirrorWindowCard(
                t: t,
                showHUD: true,
                hudOpacity: hudAlpha,
                showMicMeter: true,
                cameraName: cameraSwitch ? "iPhone Continuity Camera" : "FaceTime HD Camera",
                reactionsTime: nil,
                flashOpacity: 0
            )
            .scaleEffect(1.06)

            // Feature callout badges
            HStack(spacing: 18) {
                featureTag(icon: "sparkles", text: "Liquid Glass UI")
                featureTag(icon: "mic.fill", text: "Echo-Free Meter")
                featureTag(icon: "keyboard", text: "⌘⇧M Hotkey")
            }
        }
        .opacity(enter * fadeOut)
    }

    // MARK: Scene 4 (13.6 - 18.0s): Reactions + Snap Studio
    @ViewBuilder
    private func scene4ReactionsAndSnap(localT: Double) -> some View {
        let enter = easeOutCubic(progress(localT, start: 0.0, end: 0.45))
        let isSnapPhase = localT >= 2.05
        let flash = localT >= 1.95 && localT < 2.25 ? (1.0 - abs(localT - 2.08) / 0.17) * 0.9 : 0.0
        let snapEnter = springOut(progress(localT, start: 2.1, end: 2.75))
        let doodleProgress = clamp01((localT - 2.6) / 1.1)
        let fadeOut = 1.0 - easeInOutCubic(progress(localT, start: 3.95, end: 4.4))

        VStack(spacing: 44) {
            VStack(spacing: 14) {
                Text(isSnapPhase ? "3. Snap Studio Polaroids" : "3. Reactions Playground")
                    .font(.system(size: 54, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                Text(isSnapPhase ? "Capture, doodle with markers, caption, copy & export PNG." : "Test macOS video reactions & bursts right in the mirror.")
                    .font(.system(size: 32, weight: .medium, design: .rounded))
                    .foregroundStyle(.white.opacity(0.75))
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 70)
            }

            if !isSnapPhase {
                PocketMirrorWindowCard(
                    t: t,
                    showHUD: true,
                    hudOpacity: 1.0,
                    showMicMeter: true,
                    cameraName: "FaceTime HD Camera",
                    reactionsTime: localT,
                    flashOpacity: max(0, flash)
                )
            } else {
                // Polaroid Snap Studio Card
                VStack(spacing: 24) {
                    VStack(spacing: 22) {
                        ZStack {
                            MockPersonPortrait(t: 14.0)
                            Path { p in
                                p.move(to: CGPoint(x: 130, y: 120))
                                p.addQuadCurve(to: CGPoint(x: 240, y: 78), control: CGPoint(x: 175, y: 65))
                                p.move(to: CGPoint(x: 470, y: 105))
                                p.addLine(to: CGPoint(x: 535, y: 66))
                                p.move(to: CGPoint(x: 485, y: 145))
                                p.addLine(to: CGPoint(x: 555, y: 128))
                            }
                            .trim(from: 0, to: doodleProgress)
                            .stroke(Color(red: 1.0, green: 0.82, blue: 0.25), style: StrokeStyle(lineWidth: 10, lineCap: .round))
                        }
                        .frame(width: 620, height: 410)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

                        Text("Ready for the standup!")
                            .font(.system(size: 32, weight: .semibold, design: .rounded))
                            .foregroundStyle(.black.opacity(0.82))
                            .padding(.bottom, 8)
                    }
                    .padding(28)
                    .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Color(red: 0.98, green: 0.97, blue: 0.95)))
                    .shadow(color: .black.opacity(0.45), radius: 36, y: 16)
                    .scaleEffect(0.84 + 0.16 * snapEnter)
                    .rotationEffect(.degrees(-2.0 * snapEnter))
                }
            }
        }
        .opacity(enter * fadeOut)
    }

    // MARK: Scene 5 (18.0 - 21.0s): Customization & Privacy
    @ViewBuilder
    private func scene5SettingsAndPrivacy(localT: Double) -> some View {
        let enter = easeOutCubic(progress(localT, start: 0.0, end: 0.5))
        let fadeOut = 1.0 - easeInOutCubic(progress(localT, start: 2.55, end: 3.0))

        VStack(spacing: 44) {
            VStack(spacing: 14) {
                Text("Lightweight & Customizable")
                    .font(.system(size: 54, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                Text("Built natively in Swift — pocket-sized, zero telemetry.")
                    .font(.system(size: 32, weight: .medium, design: .rounded))
                    .foregroundStyle(.white.opacity(0.75))
            }

            VStack(spacing: 24) {
                settingCard(
                    icon: "macwindow",
                    color: .blue,
                    title: "Below-Notch Alignment & Smart Window",
                    subtitle: "Left / Center / Right placement, gap offset, and Always on Top."
                )
                settingCard(
                    icon: "lock.shield.fill",
                    color: .green,
                    title: "Hardware Camera LED Off When Closed",
                    subtitle: "100% offline. No accounts, no tracking, no background spying."
                )
                settingCard(
                    icon: "star.fill",
                    color: .orange,
                    title: "Every Pro Feature Included Free",
                    subtitle: "Custom menu bar icons, global hotkey, zoom, & Launch at Login."
                )
            }
            .padding(.horizontal, 80)
        }
        .opacity(enter * fadeOut)
    }

    // MARK: Scene 6 (21.0 - 24.0s): Closing CTA
    @ViewBuilder
    private func scene6CTA(localT: Double) -> some View {
        let enter = springOut(progress(localT, start: 0.0, end: 0.7))

        VStack(spacing: 38) {
            if let iconImage {
                Image(nsImage: iconImage)
                    .resizable()
                    .frame(width: 240, height: 240)
                    .shadow(color: Color.blue.opacity(0.5), radius: 40, y: 16)
            }

            VStack(spacing: 18) {
                Text("PocketMirror")
                    .font(.system(size: 72, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)

                Text("100% Free & Open Source for macOS")
                    .font(.system(size: 36, weight: .medium, design: .rounded))
                    .foregroundStyle(.white.opacity(0.82))
            }

            VStack(spacing: 14) {
                Text("github.com/arkaprovaz/PocketMirror")
                    .font(.system(size: 32, weight: .bold, design: .monospaced))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 36)
                    .padding(.vertical, 20)
                    .background(
                        LinearGradient(colors: [Color.blue, Color.indigo], startPoint: .leading, endPoint: .trailing),
                        in: Capsule()
                    )

                Text("Clone & build in 1 command • Link in bio")
                    .font(.system(size: 28, weight: .medium, design: .rounded))
                    .foregroundStyle(.white.opacity(0.7))
            }
        }
        .scaleEffect(0.88 + 0.12 * enter)
        .opacity(clamp01(localT / 0.35))
    }

    private func featureTag(icon: String, text: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 22, weight: .semibold))
                .foregroundStyle(.blue)
            Text(text)
                .font(.system(size: 24, weight: .semibold, design: .rounded))
                .foregroundStyle(.white)
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 14)
        .background(Color.white.opacity(0.11), in: Capsule())
        .overlay(Capsule().strokeBorder(.white.opacity(0.2), lineWidth: 1))
    }

    private func settingCard(icon: String, color: Color, title: String, subtitle: String) -> some View {
        HStack(spacing: 24) {
            ZStack {
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(color.opacity(0.22))
                    .frame(width: 78, height: 78)
                Image(systemName: icon)
                    .font(.system(size: 34, weight: .semibold))
                    .foregroundStyle(color)
            }
            VStack(alignment: .leading, spacing: 8) {
                Text(title)
                    .font(.system(size: 30, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                Text(subtitle)
                    .font(.system(size: 24, weight: .regular, design: .rounded))
                    .foregroundStyle(.white.opacity(0.75))
                    .lineLimit(2)
            }
            Spacer()
        }
        .padding(28)
        .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 28, style: .continuous).strokeBorder(.white.opacity(0.16), lineWidth: 1.5))
    }
}

// MARK: - Raw BGRA Frame Export (piped to ffmpeg)

func renderFrameBytes(from cgImage: CGImage, buffer: inout [UInt8]) -> Bool {
    let bytesPerRow = width * 4
    let expectedSize = bytesPerRow * height
    if buffer.count != expectedSize {
        buffer = [UInt8](repeating: 0, count: expectedSize)
    }
    let ok = buffer.withUnsafeMutableBytes { rawPtr -> Bool in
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
    return ok
}

@MainActor
func renderReel() {
    _ = NSApplication.shared
    let iconImage = NSImage(contentsOfFile: iconPath)
    let stdout = FileHandle.standardOutput
    var frameBytes: [UInt8] = []

    fputs("Rendering \(totalFrames) frames at \(width)x\(height) @ \(fps)fps...\n", stderr)

    for frame in 0..<totalFrames {
        autoreleasepool {
            let t = Double(frame) / Double(fps)
            let view = ReelFrameView(t: t, iconImage: iconImage)
            let renderer = ImageRenderer(content: view)
            renderer.scale = 1.0
            if let cgImg = renderer.cgImage, renderFrameBytes(from: cgImg, buffer: &frameBytes) {
                frameBytes.withUnsafeBytes { rawPtr in
                    let data = Data(bytesNoCopy: UnsafeMutableRawPointer(mutating: rawPtr.baseAddress!), count: rawPtr.count, deallocator: .none)
                    stdout.write(data)
                }
            }
        }
        if frame % 120 == 0 {
            fputs("  frame \(frame)/\(totalFrames)\n", stderr)
        }
    }
    fputs("Finished writing raw frames.\n", stderr)
}

MainActor.assumeIsolated {
    renderReel()
}
