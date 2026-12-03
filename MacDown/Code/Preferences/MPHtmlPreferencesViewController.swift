//
//  MPHtmlPreferencesViewController.swift
//  MacDown
//
//  Swift port of MPHtmlPreferencesViewController.{h,m}.
//

import AppKit

private func MPPrismDefaultThemeName() -> String {
    return NSLocalizedString("(Default)", comment: "Prism theme title")
}

@objc(MPHtmlPreferencesViewController)
class MPHtmlPreferencesViewController: MPPreferencesViewController, @MainActor MASPreferencesViewController {

    @IBOutlet private weak var stylesheetSelect: NSPopUpButton?
    @IBOutlet private weak var stylesheetFunctions: NSSegmentedControl?
    @IBOutlet private weak var highlightingThemeSelect: NSPopUpButton?

    // MARK: - MASPreferencesViewController

    var viewIdentifier: String {
        return "HtmlPreferences"
    }

    var toolbarItemImage: NSImage? {
        return NSImage(named: "PreferencesRendering")
    }

    var toolbarItemLabel: String? {
        return NSLocalizedString("Rendering", comment: "Preference pane title.")
    }

    // MARK: - Override

    override func viewWillAppear() {
        loadStylesheets()
        loadHighlightingThemes()
    }

    // MARK: - IBAction

    @IBAction func changeStylesheet(_ sender: NSPopUpButton) {
        let title = sender.selectedItem?.title

        // Special case: the empty item. No stylesheets will be used.
        if title == nil || title!.isEmpty {
            preferences.htmlStyleName = nil
        } else {
            // Includes "Match editor theme", stored under its own title.
            preferences.htmlStyleName = title
        }
    }

    @IBAction func changeHighlightingTheme(_ sender: NSPopUpButton) {
        let title = sender.selectedItem?.title
        if title == MPPrismDefaultThemeName() {
            preferences.htmlHighlightingThemeName = ""
        } else {
            preferences.htmlHighlightingThemeName = title
        }
    }

    @IBAction func invokeStylesheetFunction(_ sender: NSSegmentedControl) {
        switch sender.selectedSegment {
        case 0:     // Reveal
            let dirPath = MPDataDirectory(kMPStylesDirectoryName as NSString)
            let url = URL(fileURLWithPath: (dirPath as String?) ?? "")
            NSWorkspace.shared.activateFileViewerSelecting([url])
        case 1:     // Reload
            loadStylesheets()
            NotificationCenter.default.post(
                name: Notification.Name(MPDidRequestPreviewRenderNotification),
                object: self)
        default:
            break
        }
    }

    // MARK: - Private

    private func loadStylesheets() {
        stylesheetSelect?.isEnabled = false
        stylesheetSelect?.removeAllItems()

        let itemTitles = (MPListEntriesForDirectory(
            kMPStylesDirectoryName as NSString,
            MPFileNameHasExtensionProcessor(kMPStyleFileExtension as NSString)
        ) as? [String]) ?? []

        // First: follow the editor theme. Then the empty item (no stylesheet), then the files.
        stylesheetSelect?.addItem(withTitle: kMPMatchEditorThemeStyleName)
        stylesheetSelect?.addItem(withTitle: "")
        stylesheetSelect?.addItems(withTitles: itemTitles)

        if let title = preferences.htmlStyleName, !title.isEmpty {
            stylesheetSelect?.selectItem(withTitle: title)
        }

        stylesheetSelect?.isEnabled = true
    }

    private func loadHighlightingThemes() {
        highlightingThemeSelect?.isEnabled = false
        highlightingThemeSelect?.removeAllItems()

        let urls = Bundle.main.urls(forResourcesWithExtension: "css", subdirectory: "Prism/themes") ?? []
        var titles: [String] = []
        for url in urls {
            let fileName = url.lastPathComponent as NSString
            if fileName.length <= 10 { continue }
            let name = fileName.substring(with: NSRange(location: 6, length: fileName.length - 10))
            titles.append((name as NSString).capitalized)
        }

        highlightingThemeSelect?.addItem(withTitle: MPPrismDefaultThemeName())
        highlightingThemeSelect?.addItems(withTitles: titles)

        if let currentName = preferences.htmlHighlightingThemeName, !currentName.isEmpty {
            highlightingThemeSelect?.selectItem(withTitle: currentName)
        }

        if preferences.htmlSyntaxHighlighting {
            highlightingThemeSelect?.isEnabled = true
        }
    }
}
