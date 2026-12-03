//
//  MPMarkdownPreferencesViewController.swift
//  MacDown
//
//  Swift port of MPMarkdownPreferencesViewController.{h,m}.
//

import AppKit

@objc(MPMarkdownPreferencesViewController)
class MPMarkdownPreferencesViewController: MPPreferencesViewController, @MainActor MASPreferencesViewController {

    // MARK: - MASPreferencesViewController

    var viewIdentifier: String {
        return "MarkdownPreferences"
    }

    var toolbarItemImage: NSImage? {
        return NSImage(named: "PreferencesMarkdown")
    }

    var toolbarItemLabel: String? {
        return NSLocalizedString("Markdown", comment: "Preference pane title.")
    }
}
