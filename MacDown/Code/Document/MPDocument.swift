//
//  MPDocument.swift
//  MacDown
//
//  Swift port of MPDocument.{h,m}; behaviour is unchanged. The class is split over
//  several files (MPDocument+Delegates, +Actions, +Editor, +Scrolling), which share
//  everything the Objective-C class extension kept private.
//
//  Created by Tzu-ping Chung  on 6/06/2014.
//  Copyright (c) 2014 Tzu-ping Chung . All rights reserved.
//

import AppKit
import WebKit

private let kMPDefaultAutosaveName = "Untitled"

// MARK: - File-private helpers (the old NS_INLINE functions)

func MPEditorPreferenceKeyWithValueKey(_ key: String?) -> String {
    guard let key, !key.isEmpty else { return "editor" }
    let first = String(key.prefix(1)).uppercased()
    let rest = String(key.dropFirst())
    return "editor\(first)\(rest)"
}

@MainActor
let MPEditorKeysToObserve: [String: Any] = [
    "automaticDashSubstitutionEnabled": false,
    "automaticDataDetectionEnabled": false,
    "automaticQuoteSubstitutionEnabled": false,
    "automaticSpellingCorrectionEnabled": false,
    "automaticTextReplacementEnabled": false,
    "continuousSpellCheckingEnabled": false,
    "enabledTextCheckingTypes": NSNumber(value: NSTextCheckingAllTypes),
    "grammarCheckingEnabled": false,
]

let MPEditorPreferencesToObserve: [String] = [
    "editorBaseFontInfo", "extensionFootnotes",
    "editorHorizontalInset", "editorVerticalInset",
    "editorWidthLimited", "editorMaximumWidth", "editorLineSpacing",
    "editorOnRight", "editorStyleName", "editorShowWordCount",
    "editorScrollsPastEnd", "editorPaperInFullScreen", "editorShowPageBreaks",
]

private func MPRectStringForAutosaveName(_ name: String) -> String? {
    let defaults = UserDefaults.standard
    let key = "NSWindow Frame \(name)"
    return defaults.object(forKey: key) as? String
}

@MainActor
func MPGetWebViewBackgroundColor(_ webview: WebView?) -> NSColor? {
    guard let doc = webview?.mainFrameDocument else { return nil }
    guard let nodes = doc.getElementsByTagName("body"), nodes.length != 0 else { return nil }

    let bodyNode = nodes.item(0)
    let style = doc.getComputedStyle(unsafeDowncast(bodyNode!, to: DOMElement.self), pseudoElement: nil)
    return NSColor.color(htmlName: style?.backgroundColor())
}

/// `@synchronized(obj)`; like the Objective-C one it only runs `body` when `obj` is nil.
func MPSynchronized(_ obj: AnyObject?, _ body: () -> Void) {
    guard let obj else {
        body()
        return
    }
    objc_sync_enter(obj)
    defer { objc_sync_exit(obj) }
    body()
}

/// C `MIN` / `MAX` macros: they differ from Swift's `min`/`max` when an operand is NaN.
func MPMIN(_ a: CGFloat, _ b: CGFloat) -> CGFloat { return a < b ? a : b }
func MPMAX(_ a: CGFloat, _ b: CGFloat) -> CGFloat { return a < b ? b : a }

extension NSURL {
    // Was the Objective-C category `NSURL (Convert)`.
    @objc var absoluteBaseURLString: String? {
        // Remove fragment (#anchor) and query string.
        var base = absoluteString
        base = base?.components(separatedBy: "?").first
        base = base?.components(separatedBy: "#").first
        return base
    }
}

// These three are `static unsigned int` variables in hoedown_html_patch.h, which Swift 6
// refuses to reference (shared mutable state). Keep the values in sync with that header.
private let MPHoedownHTMLUseTaskList: UInt32 = 1 << 4
private let MPHoedownHTMLBlockcodeLineNumbers: UInt32 = 1 << 5
private let MPHoedownHTMLBlockcodeInformation: UInt32 = 1 << 6

// Was the Objective-C category `MPPreferences (Hoedown)`.
extension MPPreferences {
    var extensionFlags: Int32 {
        var flags: UInt32 = 0
        if extensionAutolink { flags |= HOEDOWN_EXT_AUTOLINK.rawValue }
        if extensionFencedCode { flags |= HOEDOWN_EXT_FENCED_CODE.rawValue }
        if extensionFootnotes { flags |= HOEDOWN_EXT_FOOTNOTES.rawValue }
        if extensionHighlight { flags |= HOEDOWN_EXT_HIGHLIGHT.rawValue }
        if !extensionIntraEmphasis { flags |= HOEDOWN_EXT_NO_INTRA_EMPHASIS.rawValue }
        if extensionQuote { flags |= HOEDOWN_EXT_QUOTE.rawValue }
        if extensionStrikethough { flags |= HOEDOWN_EXT_STRIKETHROUGH.rawValue }
        if extensionSuperscript { flags |= HOEDOWN_EXT_SUPERSCRIPT.rawValue }
        if extensionTables { flags |= HOEDOWN_EXT_TABLES.rawValue }
        if extensionUnderline { flags |= HOEDOWN_EXT_UNDERLINE.rawValue }
        if htmlMathJax { flags |= HOEDOWN_EXT_MATH.rawValue }
        if htmlMathJaxInlineDollar { flags |= HOEDOWN_EXT_MATH_EXPLICIT.rawValue }
        return Int32(bitPattern: flags)
    }

    var rendererFlags: Int32 {
        var flags: UInt32 = 0
        if htmlTaskList { flags |= MPHoedownHTMLUseTaskList }
        if htmlLineNumbers { flags |= MPHoedownHTMLBlockcodeLineNumbers }
        if htmlHardWrap { flags |= HOEDOWN_HTML_HARD_WRAP.rawValue }
        if htmlCodeBlockAccessory == MPCodeBlockAccessoryType.custom.rawValue {
            flags |= MPHoedownHTMLBlockcodeInformation
        }
        return Int32(bitPattern: flags)
    }
}

/// Context handed through `-printDocumentWithSettings:...` to `-document:didPrint:context:`.
final class MPPrintCallback {
    weak var delegate: AnyObject?
    let selector: Selector
    let contextInfo: UnsafeMutableRawPointer?

    init(delegate: AnyObject, selector: Selector, contextInfo: UnsafeMutableRawPointer?) {
        self.delegate = delegate
        self.selector = selector
        self.contextInfo = contextInfo
    }
}

// MARK: - MPDocument

@objc(MPDocument)
@MainActor
class MPDocument: NSDocument, NSSplitViewDelegate, NSTextViewDelegate,
                  @preconcurrency WebEditingDelegate, @preconcurrency WebFrameLoadDelegate,
                  @preconcurrency WebPolicyDelegate, @preconcurrency WebResourceLoadDelegate,
                  @preconcurrency MPRendererDataSource, @preconcurrency MPRendererDelegate {
    // The Objective-C class also declared MPAutosaving. In Swift its -autosaveName method
    // would clash with the autosaveName property (same selector); nothing uses the protocol.

    // MARK: Outlets and state (the Objective-C class extension)

    @IBOutlet weak var toolbar: NSToolbar!
    @IBOutlet weak var splitView: MPDocumentSplitView!
    @IBOutlet weak var editorContainer: NSView!
    @IBOutlet unowned(unsafe) var editor: MPEditorView!
    @IBOutlet weak var editorPaddingBottom: NSLayoutConstraint!
    @IBOutlet weak var preview: WebView!
    @IBOutlet weak var wordCountWidget: NSPopUpButton!
    @IBOutlet var toolbarController: MPToolbarController!
    @objc var autosaveName: String? {
        didSet { splitView?.autosaveName = autosaveName }
    }
    var highlighter: HGMarkdownHighlighter?
    var renderer: MPRenderer?
    var previousSplitRatio: CGFloat = -1.0
    /// Paper mode (distraction-free writing in full screen): whether it is on, and whether it hid the
    /// preview pane, so that leaving full screen can bring it back.
    var paperModeActive = false
    /// File name of this untitled document's draft in the drafts folder (see `MPDraftStore`).
    var draftName: String?
    var draftSaveItem: DispatchWorkItem?
    var paperModeHidPreview = false
    var manualRender = false
    var copying = false
    @objc var printing = false
    var shouldHandleBoundsChange = true
    var isPreviewReady = false
    var currentBaseUrl: URL?
    var lastPreviewScrollTop: CGFloat = 0
    var totalWords: UInt = 0 {
        didSet {
            let key = NSLocalizedString("WORDS_PLURAL_STRING", comment: "")
            let rule = (NSLocalizedString("JJ_PLURAL_FORM_RULE", comment: "") as NSString).integerValue
            wordsMenuItem?.title = JJPluralForm.pluralString(
                forNumber: totalWords, withPluralForms: key, using: JJPluralRule(rawValue: UInt(bitPattern: rule)) ?? .asian, localizeNumeral: false)
        }
    }
    var totalCharacters: UInt = 0 {
        didSet {
            let key = NSLocalizedString("CHARACTERS_PLURAL_STRING", comment: "")
            let rule = (NSLocalizedString("JJ_PLURAL_FORM_RULE", comment: "") as NSString).integerValue
            charMenuItem?.title = JJPluralForm.pluralString(
                forNumber: totalCharacters, withPluralForms: key, using: JJPluralRule(rawValue: UInt(bitPattern: rule)) ?? .asian, localizeNumeral: false)
        }
    }
    var totalCharactersNoSpaces: UInt = 0 {
        didSet {
            let key = NSLocalizedString("CHARACTERS_NO_SPACES_PLURAL_STRING", comment: "")
            let rule = (NSLocalizedString("JJ_PLURAL_FORM_RULE", comment: "") as NSString).integerValue
            charNoSpacesMenuItem?.title = JJPluralForm.pluralString(
                forNumber: totalCharactersNoSpaces, withPluralForms: key, using: JJPluralRule(rawValue: UInt(bitPattern: rule)) ?? .asian, localizeNumeral: false)
        }
    }
    var wordsMenuItem: NSMenuItem?
    var charMenuItem: NSMenuItem?
    var charNoSpacesMenuItem: NSMenuItem?
    var needsToUnregister = false
    var alreadyRenderingInWeb = false
    var renderToWebPending = false
    var renderCompletionHandler: (() -> Void)?
    var webViewHeaderLocations: [NSNumber]?
    var editorHeaderLocations: [NSNumber]?
    var inLiveScroll = false
    var lastHtmlExportOperation: (() -> Void)?
    var lastPdfExportOperation: (() -> Void)?

    // Store file content in initializer until nib is loaded.
    var loadedString: String?

    // External changes (see MPDocument+ExternalChanges.swift).
    var externalChangeCheckScheduled = false
    var externalChangePromptActive = false
    var diffSheet: MPDiffSheet?

    // MARK: - Accessor

    // nonisolated: MPRenderer reads the preference-backed renderer delegate methods below on its
    // background parse queue, as it always did.
    @objc nonisolated var preferences: MPPreferences {
        return MPPreferences.sharedInstance()
    }

    @objc var markdown: String? {
        get { return editor?.string }
        set { editor?.string = newValue ?? "" }
    }

    @objc var html: String? {
        return renderer?.currentHtml
    }

    var toolbarVisible: Bool {
        return windowForSheet?.toolbar?.isVisible ?? false
    }

    @objc var previewVisible: Bool {
        return (preview?.frame.size.width ?? 0.0) != 0.0
    }

    @objc var editorVisible: Bool {
        return (editorContainer?.frame.size.width ?? 0.0) != 0.0
    }

    var needsHtml: Bool {
        if preferences.markdownManualRender {
            return false
        }
        return previewVisible || preferences.editorShowWordCount
    }

    // MARK: - Override

    override init() {
        super.init()

        isPreviewReady = false
        shouldHandleBoundsChange = true
        previousSplitRatio = -1.0
    }

    override var windowNibName: NSNib.Name? {
        return "MPDocument"
    }

    override func windowControllerDidLoadNib(_ controller: NSWindowController) {
        super.windowControllerDidLoadNib(controller)

        let defaults = UserDefaults.standard

        // All files use their absolute path to keep their window states.
        var autosaveName = kMPDefaultAutosaveName
        if let fileURL {
            autosaveName = fileURL.absoluteString
        }
        _ = controller.window?.setFrameAutosaveName(autosaveName)
        if let window = controller.window { registerPaperModeObservers(for: window) }
        self.autosaveName = autosaveName

        // Perform initial resizing manually because for some reason untitled
        // documents do not pick up the autosaved frame automatically in 10.10.
        var rectString = MPRectStringForAutosaveName(autosaveName)
        if rectString == nil {
            rectString = MPRectStringForAutosaveName(kMPDefaultAutosaveName)
        }
        if let rectString {
            controller.window?.setFrame(from: rectString)
        }

        highlighter = HGMarkdownHighlighter(textView: editor, waitInterval: 0.0)
        renderer = MPRenderer()
        renderer?.dataSource = self
        renderer?.delegate = self

        for key in MPEditorPreferencesToObserve {
            defaults.addObserver(self, forKeyPath: key, options: .new, context: nil)
        }
        for key in MPEditorKeysToObserve.keys {
            editor.addObserver(self, forKeyPath: key, options: .new, context: nil)
        }

        editor.postsFrameChangedNotifications = true
        preview.frameLoadDelegate = self
        preview.policyDelegate = self
        preview.editingDelegate = self
        preview.resourceLoadDelegate = self

        let center = NotificationCenter.default
        center.addObserver(self, selector: #selector(editorTextDidChange(_:)),
                           name: NSText.didChangeNotification, object: editor)
        center.addObserver(self, selector: #selector(userDefaultsDidChange(_:)),
                           name: UserDefaults.didChangeNotification, object: UserDefaults.standard)
        center.addObserver(self, selector: #selector(editorBoundsDidChange(_:)),
                           name: NSView.boundsDidChangeNotification,
                           object: editor.enclosingScrollView?.contentView)
        center.addObserver(self, selector: #selector(editorFrameDidChange(_:)),
                           name: NSView.frameDidChangeNotification, object: editor)
        center.addObserver(self, selector: #selector(didRequestEditorReload(_:)),
                           name: NSNotification.Name(MPDidRequestEditorSetupNotification), object: nil)
        center.addObserver(self, selector: #selector(didRequestPreviewReload(_:)),
                           name: NSNotification.Name(MPDidRequestPreviewRenderNotification), object: nil)
        center.addObserver(self, selector: #selector(willStartLiveScroll(_:)),
                           name: NSScrollView.willStartLiveScrollNotification,
                           object: editor.enclosingScrollView)
        center.addObserver(self, selector: #selector(didEndLiveScroll(_:)),
                           name: NSScrollView.didEndLiveScrollNotification,
                           object: editor.enclosingScrollView)
        // (The original checked kCFCoreFoundationVersionNumber >= 10.9 here; always true.)
        center.addObserver(self, selector: #selector(previewDidLiveScroll(_:)),
                           name: NSScrollView.didEndLiveScrollNotification,
                           object: previewScrollView)

        needsToUnregister = true

        wordsMenuItem = NSMenuItem(title: "", action: nil, keyEquivalent: "")
        charMenuItem = NSMenuItem(title: "", action: nil, keyEquivalent: "")
        charNoSpacesMenuItem = NSMenuItem(title: "", action: nil, keyEquivalent: "")

        let wordCountWidget = self.wordCountWidget
        wordCountWidget?.removeAllItems()
        wordCountWidget?.menu?.addItem(wordsMenuItem!)
        wordCountWidget?.menu?.addItem(charMenuItem!)
        wordCountWidget?.menu?.addItem(charNoSpacesMenuItem!)
        wordCountWidget?.selectItem(at: preferences.editorWordCountType)
        wordCountWidget?.alphaValue = 0.9
        wordCountWidget?.isHidden = !preferences.editorShowWordCount
        wordCountWidget?.isEnabled = false

        // These needs to be queued until after the window is shown, so that editor
        // can have the correct dimention for size-limiting and stuff. See
        // https://github.com/uranusjr/macdown/issues/236
        OperationQueue.main.addOperation {
            MainActor.assumeIsolated {
                // The document may have been closed already (Objective-C ignored messages to the
                // released outlets; Swift traps on them).
                guard self.needsToUnregister else { return }
                self.setupEditor(nil)
                self.redrawDivider()
                self.reloadFromLoadedString()

                if self.preferences.previewMode {
                    self.setSplitViewDividerLocation(0)
                }
            }
        }
    }

    func reloadFromLoadedString() {
        if let loadedString, editor != nil, let renderer, let highlighter {
            editor.string = loadedString
            self.loadedString = nil
            renderer.parseAndRenderNow()
            highlighter.parseAndHighlightNow()
        }
    }

    /// An untitled document is never lost: closing it keeps its text as a draft instead of asking to save.
    override func canClose(withDelegate delegate: Any, shouldClose shouldCloseSelector: Selector?,
                           contextInfo: UnsafeMutableRawPointer?) {
        if MPDraftStore.save(self) { updateChangeCount(.changeCleared) }
        super.canClose(withDelegate: delegate, shouldClose: shouldCloseSelector, contextInfo: contextInfo)
    }

    override func close() {
        if needsToUnregister {
            // Close can be called multiple times, but this can only be done once.
            // http://www.cocoabuilder.com/archive/cocoa/240166-nsdocument-close-method-calls-itself.html
            needsToUnregister = false

            // Need to cleanup these so that callbacks won't crash the app.
            highlighter?.deactivate()
            highlighter?.targetTextView = nil
            highlighter = nil
            renderer = nil
            preview?.frameLoadDelegate = nil
            preview?.policyDelegate = nil

            NotificationCenter.default.removeObserver(self)

            let defaults = UserDefaults.standard

            for key in MPEditorPreferencesToObserve {
                defaults.removeObserver(self, forKeyPath: key)
            }
            for key in MPEditorKeysToObserve.keys {
                editor?.removeObserver(self, forKeyPath: key)
            }
        }

        super.close()
        (NSApp.delegate as? MPMainController)?.snapshotSession()
    }

    override class var autosavesInPlace: Bool {
        return true
    }

    override class var writableTypes: [String] {
        return ["net.daringfireball.markdown"]
    }

    override var isDocumentEdited: Bool {
        // Prevent save dialog on an unnamed, empty document. The file will still
        // show as modified (because it is), but no save dialog will be presented
        // when the user closes it.
        if presentedItemURL == nil && (editor?.string.isEmpty ?? true) {
            return false
        }
        return super.isDocumentEdited
    }

    // NSDocument declares the write/read/data overrides nonisolated; they are called on the
    // main thread (canConcurrentlyReadDocumentsOfType: and friends are not overridden).
    nonisolated override func write(to url: URL, ofType typeName: String) throws {
        try MainActor.assumeIsolated { try self.mpWrite(to: url, ofType: typeName) }
    }

    private func mpWrite(to url: URL, ofType typeName: String) throws {
        if preferences.editorEnsuresNewlineAtEndOfFile, let editor {
            let newline = NSCharacterSet.newlines as NSCharacterSet
            let text = editor.string as NSString
            let end = text.length
            if end != 0 && !newline.characterIsMember(text.character(at: end - 1)) {
                let selection = editor.selectedRange()
                editor.insertText("\n", replacementRange: NSRange(location: end, length: 0))
                editor.setSelectedRange(selection)
            }
        }
        try super.write(to: url, ofType: typeName)
        let controller = NSDocumentController.shared
        controller.mp_noteNewRecentDocumentURL(url)
    }

    nonisolated override func data(ofType typeName: String) throws -> Data {
        return try MainActor.assumeIsolated { try self.mpData(ofType: typeName) }
    }

    private func mpData(ofType typeName: String) throws -> Data {
        guard let string = editor?.string, let data = string.data(using: .utf8) else {
            throw CocoaError(.fileWriteUnknown)
        }
        return data
    }

    nonisolated override func read(from data: Data, ofType typeName: String) throws {
        try MainActor.assumeIsolated { try self.mpRead(from: data, ofType: typeName) }
    }

    private func mpRead(from data: Data, ofType typeName: String) throws {
        guard let content = NSString(data: data, encoding: String.Encoding.utf8.rawValue) else {
            // The Objective-C version returned NO without an error here.
            throw CocoaError(.fileReadUnknown)
        }

        loadedString = content as String
        reloadFromLoadedString()

        // Ensure the file is registered for the system "Open Recent" menu.
        let controller = NSDocumentController.shared
        controller.mp_noteNewRecentDocumentURL(fileURL)
        DispatchQueue.main.async { (NSApp.delegate as? MPMainController)?.snapshotSession() }
    }

    override func prepareSavePanel(_ savePanel: NSSavePanel) -> Bool {
        savePanel.isExtensionHidden = false
        if let fileURL, fileURL.isFileURL {
            var path = fileURL.path

            // Use path of parent directory if this is a file. Otherwise this is it.
            var isDir: ObjCBool = false
            let exists = FileManager.default.fileExists(atPath: path, isDirectory: &isDir)
            if !exists || !isDir.boolValue {
                path = (path as NSString).deletingLastPathComponent
            }

            savePanel.directoryURL = URL(fileURLWithPath: path)
        } else {
            // Suggest a file name for new documents.
            var fileName: String? = presumedFileName
            if let name = fileName, !(name as NSString).hasExtension("md") {
                fileName = (name as NSString).appendingPathExtension("md")
                savePanel.nameFieldStringValue = fileName!
            }
        }

        // Get supported extensions from plist
        savePanel.allowedFileTypes = MPDocument.supportedExtensions
        savePanel.allowsOtherFileTypes = true   // Allow all extensions.

        return super.prepareSavePanel(savePanel)
    }

    static let supportedExtensions: [String] = {
        var supportedExtensions: [String] = []
        let infoDict = Bundle.main.infoDictionary
        for docType in (infoDict?["CFBundleDocumentTypes"] as? [[String: Any]]) ?? [] {
            if let exts = docType["CFBundleTypeExtensions"] as? [String], !exts.isEmpty {
                supportedExtensions.append(contentsOf: exts)
            }
        }
        return supportedExtensions
    }()

    override var printInfo: NSPrintInfo {
        get {
            let info: NSPrintInfo? = super.printInfo
            let result = info ?? (NSPrintInfo.shared.copy() as! NSPrintInfo)
            result.horizontalPagination = .automatic
            result.verticalPagination = .automatic
            result.isVerticallyCentered = false
            return result
        }
        set { super.printInfo = newValue }
    }

    @IBAction override func printDocument(_ sender: Any?) {
        // Prepare the document first, as print panel shows preview.
        performAfterRender {
            super.printDocument(sender)
        }
    }

    override func printOperation(withSettings printSettings: [NSPrintInfo.AttributeKey: Any]) throws -> NSPrintOperation {
        let info = printInfo.copy() as! NSPrintInfo
        info.dictionary().addEntries(from: printSettings)

        let view = preview?.mainFrame.frameView
        guard let op = view?.printOperation(with: info) else {
            throw CocoaError(.userCancelled)
        }
        return op
    }

    override func print(withSettings printSettings: [NSPrintInfo.AttributeKey: Any],
                        showPrintPanel: Bool, delegate: Any?,
                        didPrint didPrintSelector: Selector?, contextInfo: UnsafeMutableRawPointer?) {
        printing = true
        // Note: the Objective-C version built an NSInvocation here from
        // +[NSMethodSignature methodSignatureForSelector:], which raised whenever a
        // delegate was passed; the app never passes one. This forwards to the delegate
        // as NSDocument documents it instead.
        var context: UnsafeMutableRawPointer? = nil
        if let delegate = delegate as AnyObject?, let didPrintSelector {
            let callback = MPPrintCallback(delegate: delegate, selector: didPrintSelector, contextInfo: contextInfo)
            context = Unmanaged.passRetained(callback).toOpaque()
        }
        super.print(withSettings: printSettings, showPrintPanel: showPrintPanel, delegate: self,
                    didPrint: #selector(document(_:didPrint:context:)), contextInfo: context)
    }

    @objc(document:didPrint:context:)
    func document(_ doc: NSDocument, didPrint ok: Bool, context: UnsafeMutableRawPointer?) {
        (doc as? MPDocument)?.printing = false
        if let context {
            let callback = Unmanaged<MPPrintCallback>.fromOpaque(context).takeRetainedValue()
            if let delegate = callback.delegate {
                typealias DidPrint = @convention(c) (AnyObject, Selector, AnyObject, Bool, UnsafeMutableRawPointer?) -> Void
                let imp = delegate.method(for: callback.selector)
                unsafeBitCast(imp, to: DidPrint.self)(delegate, callback.selector, doc, ok, callback.contextInfo)
            }
        }
    }

    override func validateUserInterfaceItem(_ item: any NSValidatedUserInterfaceItem) -> Bool {
        var result = super.validateUserInterfaceItem(item)
        let action = item.action
        if action == #selector(exportHtmlAgain(_:)) {
            result = lastHtmlExportOperation != nil
        }
        if action == #selector(exportPdfAgain(_:)) {
            result = lastPdfExportOperation != nil
        }
        if action == #selector(toggleDistractionFree(_:)) {
            (item as? NSMenuItem)?.state = paperModeActive ? .on : .off
        }
        if action == #selector(toggleToolbar(_:)) {
            let it = item as? NSMenuItem
            it?.title = toolbarVisible ?
                NSLocalizedString("Hide Toolbar", comment: "Toggle reveal toolbar") :
                NSLocalizedString("Show Toolbar", comment: "Toggle reveal toolbar")
        } else if action == #selector(togglePreviewPane(_:)) {
            let it = item as? NSMenuItem
            it?.isHidden = (!previewVisible && previousSplitRatio < 0.0)
            it?.title = previewVisible ?
                NSLocalizedString("Hide Preview Pane", comment: "Toggle preview pane menu item") :
                NSLocalizedString("Restore Preview Pane", comment: "Toggle preview pane menu item")
        } else if action == #selector(toggleEditorPane(_:)) {
            let it = item as? NSMenuItem
            it?.title = editorVisible ?
                NSLocalizedString("Hide Editor Pane", comment: "Toggle editor pane menu item") :
                NSLocalizedString("Restore Editor Pane", comment: "Toggle editor pane menu item")
        }
        return result
    }
}
