//
//  MPGeneralPreferencesViewController.swift
//  MacDown
//
//  Swift port of MPGeneralPreferencesViewController.{h,m}.
//

import AppKit

@objc(MPGeneralPreferencesViewController)
class MPGeneralPreferencesViewController: MPPreferencesViewController, @MainActor MASPreferencesViewController {

    @IBOutlet private weak var autoRenderingToggle: NSButton?

    // MARK: - MASPreferencesViewController

    var viewIdentifier: String {
        return "GeneralPreferences"
    }

    var toolbarItemImage: NSImage? {
        return NSImage(named: "PreferencesGeneral")
    }

    var toolbarItemLabel: String? {
        return NSLocalizedString("General", comment: "Preference pane title.")
    }

    // MARK: - IBAction

    @IBAction func updateWordCounterVisibility(_ sender: Any?) {
        if let toggle = autoRenderingToggle, (sender as AnyObject?) === toggle {
            if toggle.state != .on {
                preferences.editorShowWordCount = false
            }
        }
    }
}
