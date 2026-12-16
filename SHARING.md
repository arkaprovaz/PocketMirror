# Sharing & Testing PocketMirror on Another MacBook

PocketMirror is a lightweight, self-contained macOS `.app` bundle (`arm64`, macOS 14.0+) signed with an ad-hoc signature (`codesign --sign -`). The easiest way to share it is using **`PocketMirror.dmg`**, which includes `PocketMirror.app`, an `Applications` shortcut for drag-and-drop installation, and a `How to Open (Security Guide).txt` file.

---

## 1. Create or Download the DMG

- **Download:** Grab **`PocketMirror.dmg`** directly from the **[GitHub Releases](https://github.com/arkaprovaz/PocketMirror/releases)** page, **or**
- **Build Locally:**
  ```bash
  cd "/Users/arkaprova/Work/Personal Projects/PocketMirror"
  ./build_mac_app.sh
  ```
  This builds both `PocketMirror.app` and `PocketMirror.dmg`. Send **`PocketMirror.dmg`** via AirDrop, Messages, Drive, etc.

> **Compatibility note:** The build targets Apple Silicon (`arm64-apple-macosx14.0`, M1 or newer on macOS 14+).

---

## 2. Install & Allow in Security (On Your Friend's MacBook)

Because the app is ad-hoc signed rather than notarized with a paid Apple Developer ID, macOS Gatekeeper will quarantine it when received from another Mac or downloaded from GitHub.

1. Double-click **`PocketMirror.dmg`** to open it.
2. Drag **`PocketMirror.app`** onto the **`Applications`** shortcut in the DMG window.
3. Allow it past Gatekeeper using **either** method below:

### Option A: System Settings (No Terminal)
1. Double-click **`/Applications/PocketMirror.app`**, then dismiss the macOS warning dialog.
2. Open **System Settings → Privacy & Security**.
3. Scroll down to the **Security** section and click **Open Anyway** next to PocketMirror.
4. Authenticate with Touch ID / password and click **Open**.

### Option B: Terminal (Fastest — Also Resolves "App is Damaged" Warnings)
Run this once after dragging `PocketMirror.app` into `/Applications`:

```bash
xattr -cr /Applications/PocketMirror.app
```

Then double-click **`/Applications/PocketMirror.app`** to launch.

---

## 3. Testing Checklist

1. **Menu Bar Icon:** Look in the top-right **menu bar** for the Hand Mirror icon (hovering shows `PocketMirror`).
2. **Permissions:** Click the menu bar icon (or press `⌘⇧M`) and allow **Camera** access when prompted (and **Microphone** access if you enable **Mic**).
3. **Notch / Camera Edge Trigger:**
   - **Notch MacBooks:** Hover over the notch to see the glowing edge + ripple (`1.4s` dwell shows *"Click to open mirror"*), and click the notch to toggle the mirror.
   - **Non-Notch MacBooks:** Hover at the top-center bezel edge above the menu bar / under the webcam to trigger the hot edge.
4. **Controls & Options:**
   - Hover over the mirror window to reveal the camera switcher, Mic Check meter, Reactions, Snap Studio, and Preferences (`⚙️`).
   - Right-click the menu bar icon for **Pop Out Smart Window**, **Keep Window Always on Top**, **Window Location**, and **Preferences**.
