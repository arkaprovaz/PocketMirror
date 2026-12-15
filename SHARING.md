# Sharing & Testing PocketMirror on Another MacBook

PocketMirror is a lightweight, self-contained macOS `.app` bundle (`arm64`, macOS 14.0+) signed with an ad-hoc signature (`codesign --sign -`). Follow the steps below to send it to a friend's MacBook and run it cleanly.

---

## 1. Package the App (On Your Mac)

Always use `ditto` to zip a `.app` bundle so macOS executable permissions and bundle attributes are preserved:

```bash
cd "/Users/arkaprova/Work/Personal Projects/PocketMirror"
ditto -c -k --sequesterRsrc --keepParent PocketMirror.app PocketMirror.zip
```

Send **`PocketMirror.zip`** via AirDrop, Messages, Drive, etc.

> **Compatibility note:** The default build targets Apple Silicon (`arm64-apple-macosx14.0`, M1 or newer on macOS 14+).

---

## 2. Install & Open (On Your Friend's MacBook)

Because the app is ad-hoc signed rather than notarized with an Apple Developer ID, macOS Gatekeeper will quarantine it when received from another Mac.

1. Double-click `PocketMirror.zip` to unzip it.
2. Drag **`PocketMirror.app`** into **`/Applications`**.
3. Allow it past Gatekeeper using **one** of the two methods below:

### Option A: System Settings (No Terminal)
1. Double-click **`/Applications/PocketMirror.app`**, then dismiss the macOS warning dialog.
2. Open **System Settings → Privacy & Security**.
3. Scroll down to the **Security** section and click **Open Anyway** next to PocketMirror.
4. Authenticate with Touch ID / password and click **Open**.

### Option B: Terminal (Fastest — Also Resolves "App is Damaged" Warnings)
Run this once after moving the app to `/Applications`:

```bash
xattr -cr /Applications/PocketMirror.app
```

Then double-click **`/Applications/PocketMirror.app`** to launch.

---

## 3. Testing Checklist

1. **Menu Bar Icon:** Look in the top-right **menu bar** for the PocketMirror icon (the app stays out of the Dock).
2. **Permissions:** Click the menu bar icon (or press `⌘⇧M`) and allow **Camera** access when prompted (and **Microphone** access if you enable **Mic**).
3. **Notch / Camera Edge Trigger:**
   - **Notch MacBooks:** Hover over the notch to see the glowing edge + ripple (`1.4s` dwell shows *"Click to open mirror"*), and click the notch to toggle the mirror.
   - **Non-Notch MacBooks:** Hover at the top-center edge directly above the menu bar / under the webcam to trigger the hot edge.
4. **Controls & Options:**
   - Hover over the mirror window to reveal the camera switcher, Mic Check meter, Reactions, Snap Studio, and Preferences (`⚙️`).
   - Right-click the menu bar icon for **Pop Out Smart Window**, **Keep Window Always on Top**, **Window Location**, and **Preferences**.
