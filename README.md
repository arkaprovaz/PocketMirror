<p align="center">
  <img src="docs/images/icon.png" width="112" height="112" alt="PocketMirror App Icon" />
</p>

<h1 align="center">PocketMirror</h1>

<p align="center">
  <strong>Your instant, native macOS camera &amp; mic check—tucked right into your menu bar and MacBook notch. 100% free, zero bloat.</strong>
</p>

<p align="center">
  <img src="https://img.shields.io/badge/platform-macOS%2014%2B%20(Apple%20Silicon)-blue" alt="Platform macOS 14+" />
  <img src="https://img.shields.io/badge/Swift-6-orange" alt="Swift 6" />
  <img src="https://img.shields.io/badge/UI-AppKit%20%2B%20SwiftUI%20Liquid%20Glass-purple" alt="SwiftUI Liquid Glass" />
  <img src="https://img.shields.io/badge/size-~1.4%20MB-green" alt="Bundle size ~1.4 MB" />
  <img src="https://img.shields.io/badge/price-100%25%20Free-brightgreen" alt="100% Free" />
</p>

---

## Why PocketMirror?

Before joining a Zoom, Google Meet, Teams, or FaceTime call—or before hitting record on a Loom or livestream—you often just want a **one-second check** of your framing, lighting, hair, background, and microphone. Launching Photo Booth or a conferencing client just to check your camera is slow, heavy, and clutters your screen.

**PocketMirror** gives you a zero-clutter, hardware-accelerated camera mirror right from your macOS menu bar, global keyboard shortcut, or MacBook camera notch—and shuts the camera & microphone off the instant you close it.

---

## How It Looks

<p align="center">
  <img src="docs/images/mirror-preview.png" width="680" alt="PocketMirror UI Preview" />
</p>
<p align="center">
  <em>Rendered UI preview: Clean rounded-rectangle mirror window positioned below a glowing MacBook notch, with Liquid Glass HUD controls.</em>
</p>

### Notch Hover Glow & Dwell Hint

Hover over your MacBook notch (or the top-center camera bezel edge on non-notch MacBooks) to light up the edge with a smooth ripple wave. Keep your cursor there for **1.4 seconds**, and a subtle **`Click to open mirror`** hint fades in—while keeping every pixel below the notch 100% click-through.

<p align="center">
  <img src="docs/images/notch-hover.png" width="600" alt="Notch Edge Glow and Dwell Hint Preview" />
</p>

### Snap Studio (Polaroid + Marker)

Click **Snap** to capture an instant mirror frame, doodle over it with the built-in marker tool, add a caption, and copy it to your clipboard or save as a PNG.

<p align="center">
  <img src="docs/images/snap-studio.png" width="420" alt="Snap Studio Polaroid Editor Preview" />
</p>

---

## Features

### Core Mirror Experience
- **Instant Menu Bar Preview:** Lives quietly in the macOS menu bar (`LSUIElement = true`, no Dock clutter). Click the icon or press **`⌘⇧M`** (customizable) to open or dismiss.
- **Native Liquid Glass HUD:** Uses macOS 26+ Liquid Glass (`GlassEffectContainer` and `.glassEffect`) on controls with an automatic `.ultraThinMaterial` fallback on macOS 14–15.
- **Auto-Hiding Controls:** Controls fade in smoothly when your cursor enters the mirror window and vanish when it leaves, leaving a pure rounded-rectangle camera frame.
- **Multi-Camera Switching:** Automatically detects and hot-plugs built-in FaceTime HD cameras, **Continuity Camera (iPhone)**, and external USB webcams.
- **Privacy First:** The `AVCaptureSession` (and green hardware camera LED) turns off immediately when the mirror closes.

### Window, Positioning & Triggers
- **Notch & Camera-Edge Trigger:**
  - **Notch MacBooks:** Detects the hardware notch via `NSScreen.safeAreaInsets` and `auxiliaryTopLeftArea`/`auxiliaryTopRightArea`. Hovering lights up the U-shaped notch edge with a ripple animation, reveals a dwell hint after 1.4s, and clicking toggles the mirror.
  - **Non-Notch MacBooks:** Activates a `6pt`-tall top-center hot edge directly under the bezel webcam with a matching glowing bar + ripple effect.
  - **Toggleable Visuals:** Turn the ripple & glow effect on or off independently in **Preferences → Triggers & Icons**.
- **Flexible Window Placement:** Open the mirror under the **Menu Bar Icon**, **Below Notch** (with `Left` / `Center` / `Right` alignment, horizontal offset `-260pt…+260pt`, and vertical gap `0…48pt`), **Top Right**, **Bottom Right**, **Bottom Left**, or **Remember Last Position**.
- **Smart Window & Always on Top:** Right-click the menu bar icon to pop out into a draggable, resizable **Smart Window** and toggle **Keep Window Always on Top** across all Spaces.
- **Clean Framing Settings:** Adjust horizontal mirroring, vertical flip, `1.0x–2.5x` zoom, aspect ratio (`4:3`, `16:9`, `1:1`, `3:4`), and corner radius inside **Preferences**.

### Pre-Call Utilities & Fun Extras
- **Mic Check:** Toggle the live microphone input meter directly from the mirror window to verify your mic is active and not muted or clipping—with zero audio loopback/echo—and switch audio inputs on the fly.
- **Reactions Playground:** Burst floating on-screen reactions (`❤️`, `👍`, `🎉`, `🔥`, `✨`, `🎈`) and trigger native macOS `AVCaptureDevice` video reactions when supported by your camera.
- **Snap Studio:** Instant shutter-less frame capture with Polaroid frame toggle, 6 marker colors, adjustable brush size, undo/clear, caption field, **Copy Image**, and **Save PNG…**.
- **Custom Menu Bar Icons & Launch at Login:** Pick from 7 menu bar symbols, toggle the active green indicator dot, record a custom global hotkey, and enable Launch at Login via `SMAppService`.

---

## How It Works

PocketMirror is written in pure **Swift 6**, **AppKit**, **SwiftUI**, and **AVFoundation** with **zero third-party dependencies**, keeping the entire `.app` bundle around **~1.4 MB**.

```mermaid
flowchart TD
    Trigger["Menu Bar Click / ⌘⇧M HotKey / Notch Edge"] --> Coord["AppCoordinator (AppKit)"]
    Coord --> Panel["MirrorFloatingPanel (Borderless NSPanel)"]
    Panel --> Hover["HoverTrackingHostingView (NSTrackingArea + NSMenu Observers)"]
    Hover --> UI["MirrorContentView (SwiftUI Liquid Glass HUD)"]
    UI --> CamView["CameraPreviewView (AVCaptureVideoPreviewLayer)"]
    CamMgr["CameraManager (AVCaptureSession + VideoDataOutput)"] --> CamView
    CamMgr --> Snap["SnapEditorView (CIImage Snapshot + Canvas Markup)"]
    AudioMgr["AudioMeterManager (RMS/Peak dBFS)"] --> UI
    NotchMgr["NotchTriggerManager"] --> Hit["hitPanel (Notch-only Hit Zone)"]
    NotchMgr --> Vis["visualPanel (ignoresMouseEvents = true)"]
```

### Key Engineering Details
1. **Zero-Interference Notch Architecture (`NotchTriggerManager`):**
   - Uses **two separate panels** so clicks below the notch are never intercepted:
     - `hitPanel`: strictly bounded to the physical notch cutout (`notchRect`) or a `6pt` top-bezel strip on non-notch Macs.
     - `visualPanel`: `ignoresMouseEvents = true` everywhere, rendering the notch edge contour (`NotchEdgeContour`), ripple animation, and 1.4s dwell hint below the notch without blocking any underlying mirror buttons or app menus.
2. **Smooth Button Clicks + Window Dragging (`WindowController` & `CameraPreviewView`):**
   - `isMovableByWindowBackground` is disabled on the borderless `NSPanel` so AppKit never steals `mouseDown` events from HUD buttons or `Menu` controls.
   - Instead, `PreviewHostingNSView` handles `window?.performDrag(with: event)` directly on the video surface, while `HoverTrackingHostingView` implements `acceptsFirstMouse` and tracks window-level `NSTrackingArea` + `NSMenu` tracking notifications so controls stay visible when opening dropdowns.
3. **Zero-Dependency Global Hotkey (`HotKeyManager`):**
   - Uses Carbon `RegisterEventHotKey`, so global shortcuts work across every macOS app without requiring Accessibility permissions.
4. **Hardware-Accelerated Mirror & Snapshot Pipeline (`CameraManager`):**
   - Live preview runs directly on `AVCaptureVideoPreviewLayer` with `CATransform3DMakeScale` for consistent mirroring, flipping, and zooming across built-in, Continuity, and USB cameras.
   - `AVCaptureVideoDataOutput` keeps the latest `CVPixelBuffer` ready under an `NSLock` for instant silent snapshots transformed via `CIImage`.

---

## Project Structure

```text
PocketMirror/
├── Package.swift                                  # Swift Package Manager manifest (macOS 14+)
├── build_mac_app.sh                               # Release compiler, icon generator, Info.plist & codesign script
├── SHARING.md                                     # Guide for zipping & testing on another MacBook
├── Scripts/
│   └── make_icon.swift                            # Programmatic CoreGraphics .icns generator
├── docs/
│   └── images/                                    # Rendered UI previews & icon for documentation
└── Sources/
    └── PocketMirror/
        ├── App/
        │   ├── PocketMirrorApp.swift              # @main entry point & accessory activation policy
        │   └── WindowController.swift             # AppCoordinator, status bar menu, panels & hover tracking
        ├── Models/
        │   └── AppSettings.swift                  # @Observable UserDefaults-backed preferences & SMAppService
        ├── Services/
        │   ├── CameraManager.swift                # Multi-camera AVCaptureSession, reactions & snapshot capture
        │   ├── AudioMeterManager.swift            # Zero-loopback RMS/peak microphone level meter
        │   ├── NotchTriggerManager.swift          # Dual-panel notch/camera-edge hover ripple & click trigger
        │   └── HotKeyManager.swift                # Carbon global shortcut registration
        └── Views/
            ├── CameraPreviewView.swift            # AVCaptureVideoPreviewLayer wrapper + video-surface drag
            ├── MirrorContentView.swift            # Liquid Glass HUD, camera/mic menus & reactions bar
            ├── ReactionOverlayView.swift          # Floating emoji particle burst overlay
            ├── SnapEditorView.swift               # Polaroid snap studio with marker doodle & PNG export
            └── SettingsView.swift                 # General, Window & Triggers/Icons preferences tabs
```

---

## Requirements

- **Hardware:** Apple Silicon Mac (`arm64`, M1 or newer)
- **OS:** macOS 14.0 (Sonoma) or newer *(macOS 26+ enables native Liquid Glass controls)*
- **Toolchain (to build from source):** Xcode 16+ / Swift 6+

---

## Building & Running

```bash
git clone git@github.com:arkaprovaz/PocketMirror.git
cd PocketMirror
chmod +x build_mac_app.sh
./build_mac_app.sh
open PocketMirror.app
```

You can also open `Package.swift` directly in Xcode.

---

## Sharing with Friends

Since `PocketMirror.app` is ad-hoc signed rather than notarized with an Apple Developer ID, see **[SHARING.md](SHARING.md)** for instructions on packaging `PocketMirror.zip` with `ditto` and opening it on another MacBook.

---

## Privacy

PocketMirror has **no analytics, no telemetry, and no network access**. All camera frames and microphone level calculations stay strictly in memory on your Mac and stop immediately when the preview closes.
