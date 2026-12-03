//
//  MPEditorPreferencesViewController.swift
//  MacDown
//
//  Swift port of MPEditorPreferencesViewController.{h,m}. The extern
//  MPDidRequestEditorSetupNotificationKeyName lives in MPPreferencesConstants.h.
//

import AppKit

@objc(MPEditorPreferencesViewController)
class MPEditorPreferencesViewController: MPPreferencesViewController, @MainActor MASPreferencesViewController, NSTextFieldDelegate {

    @IBOutlet private weak var fontPreviewField: NSTextField?
    @IBOutlet private weak var themeSelect: NSPopUpButton?
    @IBOutlet private weak var themeFunctions: NSSegmentedControl?

    // MARK: - MASPreferencesViewController

    var viewIdentifier: String {
        return "EditorPreferences"
    }

    var toolbarItemImage: NSImage? {
        return NSImage(named: "PreferencesEditor")
    }

    var toolbarItemLabel: String? {
        return NSLocalizedString("Editor", comment: "Preference pane title.")
    }

    // MARK: - Override

    override func viewWillAppear() {
        refreshPreview(for: preferences.editorBaseFont?.copy() as? NSFont)
        loadThemes()
    }

    // MARK: - Private

    private func refreshPreview(for font: NSFont?) {
        let text = String(format: "%@ - %.1lf", font?.displayName ?? "(null)", font?.pointSize ?? 0)
        fontPreviewField?.stringValue = text
        fontPreviewField?.font = font
    }

    private func loadThemes() {
        themeSelect?.isEnabled = false
        themeSelect?.removeAllItems()

        let itemTitles = (MPListEntriesForDirectory(
            kMPThemesDirectoryName as NSString,
            MPFileNameHasExtensionProcessor(kMPThemeFileExtension as NSString)
        ) as? [String]) ?? []

        themeSelect?.addItem(withTitle: "")
        themeSelect?.addItems(withTitles: itemTitles)

        if let title = preferences.editorStyleName, !title.isEmpty {
            themeSelect?.selectItem(withTitle: title)
        }

        themeSelect?.isEnabled = true
    }

    // MARK: - NSFontManager Delegate

    @objc func changeFont(_ sender: NSFontManager?) {
        guard let sender, let selected = sender.selectedFont else { return }
        let font = sender.convert(selected)
        refreshPreview(for: font)
        preferences.editorBaseFont = font
    }

    // MARK: - NSTextFieldDelegate

    func control(_ control: NSControl, textShouldEndEditing fieldEditor: NSText) -> Bool {
        if fieldEditor.string.isEmpty {
            fieldEditor.string = "0"
        }
        return true
    }

    // MARK: - IBAction

    @IBAction func showFontPanel(_ sender: Any?) {
        let manager = NSFontManager.shared
        manager.target = self
        manager.action = #selector(changeFont(_:))
        manager.setSelectedFont(preferences.editorBaseFont?.copy() as? NSFont ?? NSFont(), isMultiple: false)

        let panel = manager.fontPanel(true)
        panel?.orderFront(sender)
    }

    @IBAction func changeTheme(_ sender: NSPopUpButton) {
        let title = sender.selectedItem?.title

        // Special case: the first (empty) item. No stylesheets will be used.
        if title == nil || title!.isEmpty {
            preferences.editorStyleName = nil
        } else {
            preferences.editorStyleName = title
        }
    }

    @IBAction func invokeStylesheetFunction(_ sender: NSSegmentedControl) {
        switch sender.selectedSegment {
        case 0:     // Reveal
            let dirPath = MPDataDirectory(kMPThemesDirectoryName as NSString)
            let url = URL(fileURLWithPath: (dirPath as String?) ?? "")
            NSWorkspace.shared.activateFileViewerSelecting([url])
        case 1:     // Reload
            loadThemes()
            let name = MPDidRequestEditorSetupNotificationKeyName
            let key = NSStringFromSelector(#selector(getter: MPPreferences.editorStyleName))
            NotificationCenter.default.post(
                name: Notification.Name(MPDidRequestEditorSetupNotification),
                object: self, userInfo: [name: key])
        default:
            break
        }
    }
}
