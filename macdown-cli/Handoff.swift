import Foundation

/// Hands files and piped content to the app through its preferences suite.
/// The app reads these keys on launch/activation; they must match `MPGlobals.h`.
enum Handoff {
    static let filesToOpenKey = "filesToOpenOnNextLaunch"
    static let pipedContentKey = "pipedContentFileToOpenOnNextLaunch"

    /// Absolute, normalized paths; relative arguments resolve against the current directory.
    static func absolutePaths(_ arguments: [String]) -> [String] {
        let cwd = URL(fileURLWithPath: FileManager.default.currentDirectoryPath, isDirectory: true)
        var seen = Set<String>()
        var result: [String] = []
        for argument in arguments {
            let expanded = (argument as NSString).expandingTildeInPath
            let path = URL(fileURLWithPath: expanded, relativeTo: cwd).standardized.path
            if seen.insert(path).inserted { result.append(path) }
        }
        return result
    }

    static func set(_ value: Any?, forKey key: String, suite: String) {
        CFPreferencesSetValue(key as CFString, value as CFPropertyList?, suite as CFString,
                              kCFPreferencesCurrentUser, kCFPreferencesAnyHost)
    }

    static func synchronize(suite: String) {
        CFPreferencesSynchronize(suite as CFString, kCFPreferencesCurrentUser, kCFPreferencesAnyHost)
    }

    /// Tells a running app to pick up the pending files right away (it also checks on launch).
    /// Must match the name the app observes: "<bundle identifier>.handoff".
    static func notify(bundleIdentifier: String) {
        DistributedNotificationCenter.default().postNotificationName(
            Notification.Name("\(bundleIdentifier).handoff"), object: nil, userInfo: nil, deliverImmediately: true)
        // A short run-loop turn lets the notification leave the process before we exit.
        RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.2))
    }
}
