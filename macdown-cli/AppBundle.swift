import AppKit
import Foundation

/// The MacDown Refresh application this tool belongs to.
struct AppBundle {
    /// Bundle identifier of the release app; used when the tool runs outside an app bundle.
    static let defaultBundleIdentifier = "nl.funky-monkey.macdown-refresh"

    let url: URL
    let bundleIdentifier: String
    let name: String
    let version: String
    let build: String

    init?(url: URL) {
        guard let info = Bundle(url: url)?.infoDictionary,
              let identifier = info["CFBundleIdentifier"] as? String else { return nil }
        self.url = url
        bundleIdentifier = identifier
        name = (info["CFBundleDisplayName"] as? String) ?? (info["CFBundleName"] as? String) ?? "MacDown Refresh"
        version = (info["CFBundleShortVersionString"] as? String) ?? "unknown"
        build = (info["CFBundleVersion"] as? String) ?? "unknown"
    }

    /// Finds the app: the bundle this tool is installed in
    /// (`<App>.app/Contents/SharedSupport/bin/macdown`, also when started through a symlink),
    /// otherwise whichever installed app has the default bundle identifier.
    static func locate() -> AppBundle? {
        if let executable = Bundle.main.executableURL?.resolvingSymlinksInPath() {
            let app = executable.deletingLastPathComponent()  // bin
                .deletingLastPathComponent()                  // SharedSupport
                .deletingLastPathComponent()                  // Contents
                .deletingLastPathComponent()                  // <App>.app
            if app.pathExtension == "app", let bundle = AppBundle(url: app) { return bundle }
        }
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: defaultBundleIdentifier) else {
            return nil
        }
        return AppBundle(url: url)
    }
}
