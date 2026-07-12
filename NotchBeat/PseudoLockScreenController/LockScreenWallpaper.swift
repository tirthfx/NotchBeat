import AppKit
import SwiftUI

/// The lock-screen wallpaper: a user-chosen image, or the current desktop
/// wallpaper as the default. The chosen path persists in UserDefaults so it
/// survives relaunches; changing it updates the backdrop live.
@MainActor
final class LockScreenWallpaper: ObservableObject {
    @Published private(set) var image: NSImage?
    @Published private(set) var isCustom = false
    /// Blur applied to the wallpaper in the idle (widget) state, adjustable
    /// from the lock screen itself. The expanded states frost fully regardless.
    @Published var idleBlur: Double {
        didSet { UserDefaults.standard.set(idleBlur, forKey: blurKey) }
    }

    private let key = "lockscreen.wallpaperPath"
    private let blurKey = "lockscreen.wallpaperBlur"

    init() {
        idleBlur = UserDefaults.standard.double(forKey: blurKey)
        reload()
    }

    /// Loads the saved custom wallpaper if set, else the desktop wallpaper.
    func reload() {
        if let path = UserDefaults.standard.string(forKey: key),
           let custom = NSImage(contentsOfFile: path) {
            image = custom
            isCustom = true
            return
        }
        isCustom = false
        if let screen = NSScreen.main,
           let url = NSWorkspace.shared.desktopImageURL(for: screen) {
            image = NSImage(contentsOf: url)
        } else {
            image = nil
        }
    }

    /// Opens a file picker to choose a custom wallpaper image.
    func choose() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.image]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        panel.prompt = "Set Wallpaper"
        NSApp.activate(ignoringOtherApps: true)
        guard panel.runModal() == .OK, let url = panel.url else { return }
        UserDefaults.standard.set(url.path, forKey: key)
        image = NSImage(contentsOf: url)
        isCustom = true
    }

    /// Reverts to the current desktop wallpaper.
    func resetToDesktop() {
        UserDefaults.standard.removeObject(forKey: key)
        reload()
    }
}
