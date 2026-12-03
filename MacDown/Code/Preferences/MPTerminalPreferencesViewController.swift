//
//  MPTerminalPreferencesViewController.swift
//  MacDown
//
//  Swift port of MPTerminalPreferencesViewController.{h,m}, including the
//  shell utility install logic (Homebrew prefix lookup, symlink, error alerts).
//

import AppKit

private func MPGetInstallationIndicatorColor(_ installed: Bool) -> NSColor {
    struct Colors {
        static let installed = NSColor(deviceRed: 0.357, green: 0.659, blue: 0.192, alpha: 1.000)
        static let uninstalled = NSColor(deviceRed: 0.897, green: 0.231, blue: 0.21, alpha: 1.000)
    }
    return installed ? Colors.installed : Colors.uninstalled
}

@objc(MPTerminalPreferencesViewController)
class MPTerminalPreferencesViewController: MPPreferencesViewController, @MainActor MASPreferencesViewController {

    @IBOutlet private weak var supportIndicator: NSTextField?
    @IBOutlet private weak var supportTextField: NSTextField?
    @IBOutlet private weak var infoTextField: NSTextField?
    @IBOutlet private weak var locationTextField: NSTextField?
    @IBOutlet private weak var installUninstallButton: NSButton?

    // MARK: - Accessors

    @objc private var shellUtilityURL: URL? {
        didSet {
            if let url = shellUtilityURL {
                supportIndicator?.textColor = MPGetInstallationIndicatorColor(true)
                supportTextField?.stringValue = NSLocalizedString(
                    "Shell utility installed",
                    comment: "Label stating that shell utility has been installed")
                locationTextField?.stringValue = url.path
                locationTextField?.font = NSFont(
                    name: "Menlo", size: locationTextField?.font?.pointSize ?? 0)
                installUninstallButton?.title = NSLocalizedString(
                    "Uninstall", comment: "Uninstall shell utility button")
                installUninstallButton?.action = #selector(uninstallShellUtility)
            } else {
                supportIndicator?.textColor = MPGetInstallationIndicatorColor(false)
                supportTextField?.stringValue = NSLocalizedString(
                    "Shell utility not installed",
                    comment: "Label stating that shell utility has not been installed")
                locationTextField?.stringValue = NSLocalizedString(
                    "<Not installed>",
                    comment: "Displayed when shell utility is not installed")

                let font = NSFont.systemFont(ofSize: locationTextField?.font?.pointSize ?? 0)
                locationTextField?.font = NSFontManager.shared.convert(font, toHaveTrait: .italicFontMask)
                installUninstallButton?.title = NSLocalizedString(
                    "Install", comment: "Install shell utility button")
                installUninstallButton?.action = #selector(installShellUtility)
            }
        }
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        highlightMacdownInInfo()

        installUninstallButton?.target = self
        shellUtilityURL = nil
    }

    override func viewWillAppear() {
        lookForShellUtility()
    }

    // MARK: - MASPreferencesViewController

    var viewIdentifier: String {
        return "TerminalPreferences"
    }

    var toolbarItemImage: NSImage? {
        return NSImage(named: "PreferencesTerminal")
    }

    var toolbarItemLabel: String? {
        return NSLocalizedString("Terminal", comment: "Preference pane title.")
    }

    // MARK: - Private methods

    /// Searches for the the macdown shell utility and updates `shellUtilityURL` if found.
    private func lookForShellUtility() {
        resolveShellUtilityPath { [weak self] macdownPath in
            if FileManager.default.fileExists(atPath: macdownPath) {
                self?.shellUtilityURL = URL(fileURLWithPath: macdownPath)
            }
        }
    }

    /// Resolves where the shell utility lives: <Homebrew prefix>/bin/macdown when
    /// Homebrew is present (/opt/homebrew on Apple Silicon), otherwise the default
    /// /usr/local/bin/macdown. Shared by lookup and install so they cannot disagree.
    private func resolveShellUtilityPath(_ completion: @escaping (String) -> Void) {
        // The Homebrew handler is called from a notification observed on the main thread.
        nonisolated(unsafe) let completion = completion
        MPDetectHomebrewPrefixWithCompletionhandler { output in
            var macdownPath = MPCommandInstallationPath
            if let output {
                let prefix = output.trimmingCharacters(in: .whitespacesAndNewlines)
                if !prefix.isEmpty {
                    macdownPath = (prefix as NSString).appendingPathComponent("bin/macdown")
                }
            }
            completion(macdownPath)
        }
    }

    @objc private func installShellUtility() {
        // URL for macdown utility in .app bundle
        let sharedSupportURL = Bundle.main.sharedSupportURL
        let utilityBundlePath = sharedSupportURL?.appendingPathComponent("bin/macdown").path ?? ""

        let fm = FileManager.default
        if !fm.fileExists(atPath: utilityBundlePath) {
            presentShellUtilityError(
                NSLocalizedString("The command line tool was not found inside the application bundle.", comment: "Shell utility install error"))
            return
        }

        resolveShellUtilityPath { [weak self] linkPath in
            // Called on the main thread (see resolveShellUtilityPath).
            MainActor.assumeIsolated {
                var error: NSError?
                let dir = (linkPath as NSString).deletingLastPathComponent
                try? fm.createDirectory(atPath: dir, withIntermediateDirectories: true, attributes: nil)
                // Replace a stale link (e.g. from a moved app) instead of failing.
                try? fm.removeItem(atPath: linkPath)
                do {
                    try fm.createSymbolicLink(atPath: linkPath, withDestinationPath: utilityBundlePath)
                    self?.lookForShellUtility()
                    return
                } catch let e as NSError {
                    error = e
                } catch {}
                let fmt = NSLocalizedString("Could not create %@: %@\n\nYou can install it manually in Terminal:\nsudo ln -sf \"%@\" \"%@\"", comment: "Shell utility install error")
                self?.presentShellUtilityError(
                    String(format: fmt, linkPath, error?.localizedDescription ?? "(null)", utilityBundlePath, linkPath))
            }
        }
    }

    private func presentShellUtilityError(_ message: String) {
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = NSLocalizedString("Unable to install the command line tool", comment: "Shell utility install error title")
        alert.informativeText = message
        alert.runModal()
    }

    @objc private func uninstallShellUtility() {
        guard let url = shellUtilityURL else { return }
        do {
            try FileManager.default.removeItem(at: url)
            shellUtilityURL = nil
        } catch {
            presentShellUtilityError(error.localizedDescription)
        }
    }

    /// Highlights all occurences of "macdown" in the info-text
    private func highlightMacdownInInfo() {
        let infoString = (infoTextField?.stringValue ?? "") as NSString
        let attributedInfoString = NSMutableAttributedString(string: infoString as String)

        var searchRange = NSRange(location: 0, length: infoString.length)
        let infoFontSize = infoTextField?.font?.pointSize ?? 0
        let highlightFont = NSFont(name: "Menlo", size: infoFontSize)

        while searchRange.location < infoString.length {
            searchRange.length = infoString.length - searchRange.location
            let foundRange = infoString.range(of: "macdown", options: .literal, range: searchRange)

            if foundRange.location != NSNotFound {
                if let highlightFont {
                    attributedInfoString.addAttribute(.font, value: highlightFont, range: foundRange)
                }
                searchRange.location = foundRange.location + foundRange.length
            } else { // Found all occurences
                break
            }
        }

        infoTextField?.attributedStringValue = attributedInfoString
    }
}
