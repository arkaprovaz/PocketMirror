import AppKit

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        AppCoordinator.shared.start()
    }

    func applicationWillTerminate(_ notification: Notification) {
        CameraManager.shared.stop()
        AudioMeterManager.shared.stop()
        HotKeyManager.shared.unregister()
    }
}

@main
struct PocketMirrorMain {
    static func main() {
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        app.run()
    }
}
