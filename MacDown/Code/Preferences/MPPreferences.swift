//
//  MPPreferences.swift
//  MacDown
//
//  Swift port of MPPreferences.{h,m}. The properties are `@NSManaged`, which
//  (like `@dynamic`) leaves their accessors to PAPreferences: it finds them
//  through the Objective-C property list and resolves each into an
//  NSUserDefaults getter/setter under the property's own name.
//

import AppKit

private enum MPUnorderedListMarkerType: Int {
    case asterisk = 0
    case plusSign = 1
    case minusSign = 2
}

private let kMPDefaultEditorFontNameKey = "name"
private let kMPDefaultEditorFontPointSizeKey = "size"
private let kMPDefaultEditorFontName = "Menlo-Regular"
private let kMPDefaultEditorFontPointSize: CGFloat = 14.0
private let kMPDefaultEditorHorizontalInset: CGFloat = 15.0
private let kMPDefaultEditorVerticalInset: CGFloat = 30.0
private let kMPDefaultEditorLineSpacing: CGFloat = 3.0
private let kMPDefaultEditorSyncScrolling = true
private let kMPDefaultEditorThemeName = "Tomorrow+"
private let kMPDefaultHtmlStyleName = "GitHub2"

@objc(MPPreferences)
class MPPreferences: PAPreferences {

    override init() {
        super.init()

        cleanupObsoleteAutosaveValues()

        let version = Bundle.main.infoDictionary?["CFBundleVersion"] as? String

        // This is a fresh install. Set default preferences.
        if firstVersionInstalled == nil {
            firstVersionInstalled = version
            loadDefaultPreferences()

            // Post this after the initializer finishes to give others to listen
            // to this on construction.
            // The operation runs on the main queue; the object is only passed through.
            nonisolated(unsafe) let preferences = self
            OperationQueue.main.addOperation {
                NotificationCenter.default.post(
                    name: Notification.Name(MPDidDetectFreshInstallationNotification),
                    object: preferences)
            }
        }
        loadDefaultUserDefaults()
        latestVersionInstalled = version
    }

    // MARK: - Accessors

    @NSManaged var firstVersionInstalled: String?
    @NSManaged var latestVersionInstalled: String?
    @NSManaged var updateIncludesPreReleases: Bool
    @NSManaged var supressesUntitledDocumentOnLaunch: Bool
    @NSManaged var previewMode: Bool
    @NSManaged var createFileForLinkTarget: Bool

    // Extension flags.
    @NSManaged var extensionIntraEmphasis: Bool
    @NSManaged var extensionTables: Bool
    @NSManaged var extensionFencedCode: Bool
    @NSManaged var extensionAutolink: Bool
    @NSManaged var extensionStrikethough: Bool
    @NSManaged var extensionUnderline: Bool
    @NSManaged var extensionSuperscript: Bool
    @NSManaged var extensionHighlight: Bool
    @NSManaged var extensionFootnotes: Bool
    @NSManaged var extensionQuote: Bool
    @NSManaged var extensionSmartyPants: Bool

    @NSManaged var markdownManualRender: Bool

    @NSManaged var editorBaseFontInfo: [String: Any]?
    @NSManaged var editorAutoIncrementNumberedLists: Bool
    @NSManaged var editorConvertTabs: Bool
    @NSManaged var editorInsertPrefixInBlock: Bool
    @NSManaged var editorCompleteMatchingCharacters: Bool
    @NSManaged var editorSyncScrolling: Bool
    @NSManaged var editorSmartHome: Bool
    @NSManaged var editorStyleName: String?
    /// A `MPWindowAppearance` raw value: match (default), light, dark or system.
    @NSManaged var windowAppearance: String?
    @NSManaged var editorHorizontalInset: CGFloat
    @NSManaged var editorVerticalInset: CGFloat
    @NSManaged var editorLineSpacing: CGFloat
    @NSManaged var editorWidthLimited: Bool
    @NSManaged var editorMaximumWidth: CGFloat
    @NSManaged var editorPaperInFullScreen: Bool
    @NSManaged var editorShowPageBreaks: Bool
    @NSManaged var editorOnRight: Bool
    @NSManaged var editorShowWordCount: Bool
    @NSManaged var editorWordCountType: Int
    @NSManaged var editorScrollsPastEnd: Bool
    @NSManaged var editorEnsuresNewlineAtEndOfFile: Bool
    @NSManaged var editorUnorderedListMarkerType: Int

    @NSManaged var previewZoomRelativeToBaseFontSize: Bool

    @NSManaged var htmlTemplateName: String?
    @NSManaged var htmlStyleName: String?
    @NSManaged var htmlDetectFrontMatter: Bool
    @NSManaged var htmlTaskList: Bool
    @NSManaged var htmlHardWrap: Bool
    @NSManaged var htmlMathJax: Bool
    @NSManaged var htmlMathJaxInlineDollar: Bool
    @NSManaged var htmlSyntaxHighlighting: Bool
    @NSManaged var htmlHighlightingThemeName: String?
    @NSManaged var htmlLineNumbers: Bool
    @NSManaged var htmlGraphviz: Bool
    @NSManaged var htmlMermaid: Bool
    @NSManaged var htmlWavedrom: Bool
    @NSManaged var htmlCodeBlockAccessory: Int
    @NSManaged var htmlDefaultDirectoryUrl: URL?
    @NSManaged var htmlRendersTOC: Bool

    // Calculated values.
    @objc var editorBaseFontName: String? {
        return editorBaseFontInfo?[kMPDefaultEditorFontNameKey] as? String
    }

    @objc var editorBaseFontSize: CGFloat {
        return CGFloat((editorBaseFontInfo?[kMPDefaultEditorFontPointSizeKey] as? NSNumber)?.doubleValue ?? 0)
    }

    @objc var editorBaseFont: NSFont? {
        get {
            // fontWithName:size: accepts a nil name and answers nil.
            guard let name = editorBaseFontName else { return nil }
            return NSFont(name: name, size: editorBaseFontSize)
        }
        set {
            guard let font = newValue else { return }
            editorBaseFontInfo = [
                kMPDefaultEditorFontNameKey: font.fontName,
                kMPDefaultEditorFontPointSizeKey: font.pointSize,
            ]
        }
    }

    @objc var editorUnorderedListMarker: String {
        switch MPUnorderedListMarkerType(rawValue: editorUnorderedListMarkerType) {
        case .asterisk: return "* "
        case .plusSign: return "+ "
        case .minusSign: return "- "
        default: return "* "
        }
    }

    // Convenience methods.
    @objc var filesToOpen: [Any]? {
        get {
            return userDefaults().object(forKey: kMPFilesToOpenKey, inSuiteNamed: kMPApplicationSuiteName) as? [Any]
        }
        set {
            userDefaults().setObject(newValue, forKey: kMPFilesToOpenKey, inSuiteNamed: kMPApplicationSuiteName)
        }
    }

    @objc var pipedContentFileToOpen: String? {
        get {
            return userDefaults().object(forKey: kMPPipedContentFileToOpen, inSuiteNamed: kMPApplicationSuiteName) as? String
        }
        set {
            userDefaults().setObject(newValue, forKey: kMPPipedContentFileToOpen, inSuiteNamed: kMPApplicationSuiteName)
        }
    }

    // MARK: - Private

    private func cleanupObsoleteAutosaveValues() {
        let defaults = UserDefaults.standard
        var keysToRemove: [String] = []
        for key in defaults.dictionaryRepresentation().keys {
            for p in ["NSSplitView Subview Frames", "NSWindow Frame"] {
                let length = (p as NSString).length
                if !key.hasPrefix(p) || (key as NSString).length < length + 1 { continue }
                let path = (key as NSString).substring(from: length + 1)
                // NSURL (not URL): URLWithString: parsing must stay what it was.
                guard let url = NSURL(string: path), url.isFileURL else { continue }

                if !FileManager.default.fileExists(atPath: url.path ?? "") {
                    keysToRemove.append(key)
                }
                break
            }
        }
        for key in keysToRemove {
            defaults.removeObject(forKey: key)
        }
    }

    /// Load app-default preferences on first launch.
    ///
    /// Preferences that need to be initialized manually are put here, and will be
    /// applied when the user launches MacDown the first time.
    ///
    /// Avoid putting preferences that does not need initialization here. E.g. a
    /// boolean preference defaults to `false` implicitly, thus does not need
    /// initialization.
    ///
    /// Note that since this is called only when the user launches the app the first
    /// time, new preferences that breaks backward compatibility should NOT be put
    /// here. An example would be adding a boolean config to turn OFF an existing
    /// functionality. If you add the default-loading code here, existing users
    /// upgrading from an old version will not have this method invoked, thus
    /// effecting app behavior.
    ///
    /// See `loadDefaultUserDefaults`.
    private func loadDefaultPreferences() {
        extensionIntraEmphasis = true
        extensionTables = true
        extensionFencedCode = true
        extensionFootnotes = true
        editorBaseFontInfo = [
            kMPDefaultEditorFontNameKey: kMPDefaultEditorFontName,
            kMPDefaultEditorFontPointSizeKey: kMPDefaultEditorFontPointSize,
        ]
        editorStyleName = kMPDefaultEditorThemeName
        editorHorizontalInset = kMPDefaultEditorHorizontalInset
        editorVerticalInset = kMPDefaultEditorVerticalInset
        editorLineSpacing = kMPDefaultEditorLineSpacing
        editorSyncScrolling = kMPDefaultEditorSyncScrolling
        htmlStyleName = kMPMatchEditorThemeStyleName
        htmlDefaultDirectoryUrl = URL(fileURLWithPath: NSHomeDirectory(), isDirectory: true)
    }

    /// Load default preferences when the app launches.
    ///
    /// Preferences that need to be initialized manually are put here, and will be
    /// applied when the user launches MacDown.
    ///
    /// This differs from `loadDefaultPreferences` in that it is invoked *every time*
    /// MacDown is launched, making it suitable to perform backward-compatibility
    /// checks.
    private func loadDefaultUserDefaults() {
        let defaults = UserDefaults.standard
        if defaults.object(forKey: "editorPaperInFullScreen") == nil {
            editorPaperInFullScreen = true
        }
        if defaults.object(forKey: "editorShowPageBreaks") == nil {
            editorShowPageBreaks = true
        }
        if defaults.object(forKey: "editorMaximumWidth") == nil {
            editorMaximumWidth = 1000.0
        }
        if defaults.object(forKey: "editorAutoIncrementNumberedLists") == nil {
            editorAutoIncrementNumberedLists = true
        }
        if defaults.object(forKey: "editorInsertPrefixInBlock") == nil {
            editorInsertPrefixInBlock = true
        }
        if defaults.object(forKey: "htmlDetectFrontMatter") == nil {
            htmlDetectFrontMatter = true
        }
        // One-time migration: the preview now follows the editor theme. Users still on the old
        // default style, or with a preview style that simply equals their editor theme (a manual
        // match), move over; anyone who picked a different style on purpose keeps it.
        if defaults.object(forKey: "previewFollowsEditorThemeMigrated") == nil {
            let style = htmlStyleName as String?
            if style == kMPDefaultHtmlStyleName || (style != nil && style == (editorStyleName as String?)) {
                htmlStyleName = kMPMatchEditorThemeStyleName
            }
            defaults.set(true, forKey: "previewFollowsEditorThemeMigrated")
        }
        if defaults.object(forKey: "htmlTemplateName") == nil {
            htmlTemplateName = "Default"
        }
    }
}
