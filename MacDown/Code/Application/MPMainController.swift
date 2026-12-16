//
//  MPMainController.swift
//  MacDown
//
//  Swift port of MPMainController.{h,m}; behaviour is unchanged.
//
//  Created by Tzu-ping Chung  on 7/06/2014.
//  Copyright (c) 2014 Tzu-ping Chung . All rights reserved.
//

import AppKit

private let kMPTreatLastSeenStampKey = "treatLastSeenStamp"

@MainActor
private func MPOpenBundledFile(_ resource: String, _ ext: String) {
    guard let source = Bundle.main.url(forResource: resource, withExtension: ext) else { return }
    let filename = (source.absoluteString as NSString).lastPathComponent
    guard let target = NSURL.fileURL(withPathComponents: [NSTemporaryDirectory(), filename]) else { return }
    let manager = FileManager.default
    try? manager.removeItem(at: target)
    guard (try? manager.copyItem(at: source, to: target)) != nil else { return }

    let c = NSDocumentController.shared
    c.openDocument(withContentsOf: target, display: true) { document, wasOpen, error in
        guard let document, !wasOpen, error == nil else { return }
        let frame = NSScreen.main?.visibleFrame ?? .zero
        for wc in document.windowControllers {
            wc.window?.setFrame(frame, display: true)
        }
    }
}

@MainActor
private func treat() {
    guard let info = MPGetDataMap("treats"), let name = info["name"] as? String else { return }
    if !NSUserName().lowercased().hasPrefix(name) && !NSFullUserName().lowercased().hasPrefix(name) {
        return
    }

    let data = info["data"] as? [AnyHashable: Any]
    let comps = Calendar.current.dateComponents([.day, .month, .year], from: Date())
    let month = comps.month ?? 0, day = comps.day ?? 0, year = comps.year ?? 0

    let key = String(format: "%02ld%02ld", month, day)
    guard let treat = data?[key] else { return }   // No matching treat.

    let stamp = String(format: "%ld%02ld%02ld", year, month, day)

    // User has seen this treat today.
    let defaults = UserDefaults.standard
    if let seen = defaults.object(forKey: kMPTreatLastSeenStampKey) as? String, seen == stamp {
        return
    }

    defaults.set(stamp, forKey: kMPTreatLastSeenStampKey)
    guard let url = NSURL.fileURL(withPathComponents: [NSTemporaryDirectory(), key]) else { return }
    try? (treat as? Data)?.write(to: url)

    // Make sure this is opened last and immediately visible.
    let c = NSDocumentController.shared
    OperationQueue.main.addOperation {
        MainActor.assumeIsolated {
            c.openDocument(withContentsOf: url, display: true) { _, _, _ in }
        }
    }
}

@objc(MPMainController)
@MainActor
class MPMainController: NSObject, NSApplicationDelegate {

    private var _preferencesWindowController: NSWindowController?

    /// Files that were open when the app was last quit; they are opened again on the next launch.
    private static let openDocumentsKey = "MPOpenDocuments"
    private var sessionRestored = false

    @objc var preferences: MPPreferences {
        return MPPreferences.sharedInstance()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSAppleEventManager.shared().setEventHandler(
            self,
            andSelector: #selector(openUrlSchemeAppleEvent(_:withReplyEvent:)),
            forEventClass: AEEventClass(kInternetEventClass),
            andEventID: AEEventID(kAEGetURL))

        // Quit from the Dock, a script or the system arrives as an Apple event, and AppKit closes the
        // documents before it terminates. Take the snapshot of the session first.
        NSAppleEventManager.shared().setEventHandler(
            self,
            andSelector: #selector(quitAppleEvent(_:withReplyEvent:)),
            forEventClass: AEEventClass(kCoreEventClass),
            andEventID: AEEventID(kAEQuitApplication))

        // The command-line tool (macdown) writes pending files to the preferences
        // suite and posts this notification, so they open even when the app is not
        // (or cannot become) the active app. Also pick up anything written before
        // this launch finished.
        let handoffName = Bundle.main.bundleIdentifier! + ".handoff"
        DistributedNotificationCenter.default().addObserver(
            self, selector: #selector(handoffNotificationReceived(_:)),
            name: NSNotification.Name(handoffName), object: nil,
            suspensionBehavior: .deliverImmediately)
        openPendingPipedContent()
        openPendingFiles()
        // A normal launch restored the session in applicationShouldOpenUntitledFile; when the app was
        // started to open a file, bring back the rest of the last session next to it.
        restoreOpenDocuments()

        installAppearanceMenu()
        applyAppAppearance()
    }

    @objc(quitAppleEvent:withReplyEvent:)
    func quitAppleEvent(_ event: NSAppleEventDescriptor, withReplyEvent reply: NSAppleEventDescriptor) {
        NSApp.terminate(nil)
    }

    @objc func handoffNotificationReceived(_ notification: Notification) {
        openPendingPipedContent()
        openPendingFiles()
        NSApp.activate(ignoringOtherApps: true)
    }

    // Open a file from a browser with url of the form :
    // "x-macdown://open?url=file:///path/to/a/file&line=123&column=45"
    @objc(openUrlSchemeAppleEvent:withReplyEvent:)
    func openUrlSchemeAppleEvent(_ event: NSAppleEventDescriptor, withReplyEvent reply: NSAppleEventDescriptor) {
        guard let urlString = event.paramDescriptor(forKeyword: AEKeyword(keyDirectObject))?.stringValue else {
            return
        }
        guard let url = NSURL(string: urlString) else { return }
        guard let urlComponents = NSURLComponents(url: url as URL, resolvingAgainstBaseURL: false) else {
            return
        }
        guard let host = urlComponents.host, host == "open" else { return }
        guard let queryItems = urlComponents.queryItems else { return }
        guard let fileParam = value(forKey: "url", fromQueryItems: queryItems) else { return }
        let lineParam = value(forKey: "line", fromQueryItems: queryItems)
        let columnParam = value(forKey: "column", fromQueryItems: queryItems)

        guard let target = NSURL(string: fileParam) else { return }

        // NSUInteger conversion of -integerValue, as in the original (negative values wrap).
        var lineNumber = UInt(bitPattern: (lineParam.map { $0 as NSString }?.integerValue) ?? 0)
        var columnNumber = UInt(bitPattern: (columnParam.map { $0 as NSString }?.integerValue) ?? 0)
        if lineNumber < 1 { lineNumber = 1 }
        if columnNumber < 1 { columnNumber = 1 }
        let line = lineNumber, column = columnNumber
        let c = NSDocumentController.shared
        c.openDocument(withContentsOf: target as URL, display: true) { document, wasOpen, error in
            guard let document, error == nil else { return }
            let editor = document.value(forKey: "editor") as? MPEditorView
            if wasOpen {
                editor?.placeInsertionPoint(atLine: NSNumber(value: line), column: NSNumber(value: column))
            } else {
                let frame = NSScreen.main?.visibleFrame ?? .zero
                for wc in document.windowControllers {
                    wc.window?.setFrame(frame, display: true)
                }
                editor?.insertionPointLine = NSNumber(value: line)
                editor?.insertionPointColumn = NSNumber(value: column)
            }
        }
    }

    private func value(forKey key: String, fromQueryItems queryItems: [URLQueryItem]) -> String? {
        let predicate = NSPredicate(format: "name=%@", key)
        let item = (queryItems as NSArray).filtered(using: predicate).first as? URLQueryItem
        return item?.value
    }

    private var preferencesWindowController: NSWindowController {
        if _preferencesWindowController == nil {
            let vcs: [NSViewController] = [
                MPGeneralPreferencesViewController(),
                MPMarkdownPreferencesViewController(),
                MPEditorPreferencesViewController(),
                MPHtmlPreferencesViewController(),
                MPTerminalPreferencesViewController(),
            ]
            let title = NSLocalizedString("Preferences", comment: "Preferences window title.")

            let wc = MASPreferencesWindowController(viewControllers: vcs, title: title)
            _preferencesWindowController = wc
            if #available(macOS 11.0, *) {
                wc.window?.toolbarStyle = .preference
            }
        }
        return _preferencesWindowController!
    }

    @IBAction func showPreferencesWindow(_ sender: Any?) {
        preferencesWindowController.showWindow(nil)
    }

    @IBAction func showHelp(_ sender: Any?) {
        MPOpenBundledFile("help", "md")
    }

    @IBAction func showContributing(_ sender: Any?) {
        MPOpenBundledFile("contribute", "md")
    }

    // MARK: - Override

    override init() {
        super.init()

        let center = NotificationCenter.default
        center.addObserver(self, selector: #selector(showFirstLaunchTips),
                           name: NSNotification.Name(MPDidDetectFreshInstallationNotification),
                           object: preferences)
        copyFiles()
    }

    // MARK: - NSApplicationDelegate

    func applicationShouldOpenUntitledFile(_ sender: NSApplication) -> Bool {
        if (preferences.filesToOpen?.count ?? 0) != 0 || preferences.pipedContentFileToOpen != nil {
            return false
        }
        // AppKit asks this at launch when nothing else was opened: bring back the last session.
        if restoreOpenDocuments() { return false }
        return !preferences.supressesUntitledDocumentOnLaunch
    }

    func applicationDidBecomeActive(_ notification: Notification) {
        openPendingPipedContent()
        openPendingFiles()
        treat()
    }

    // MARK: - View > Appearance

    /// Adds View > Appearance (Match Theme, Light, Dark, System). The View menu is found by its
    /// "Show Toolbar" item, so this works whatever language the menus are in.
    private func installAppearanceMenu() {
        guard let mainMenu = NSApp.mainMenu else { return }
        let viewMenu = mainMenu.items.compactMap(\.submenu).first { menu in
            menu.items.contains { $0.action == Selector(("toggleToolbar:")) }
        }
        guard let viewMenu else { return }

        let title = NSLocalizedString("Appearance", comment: "View menu submenu.")
        let submenu = NSMenu(title: title)
        for mode in MPWindowAppearance.allCases {
            let item = NSMenuItem(title: mode.menuTitle, action: #selector(changeWindowAppearance(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = mode.rawValue
            submenu.addItem(item)
        }
        let parent = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        parent.submenu = submenu
        viewMenu.addItem(.separator())
        // No target: the action travels the responder chain to the front document.
        let paper = NSMenuItem(title: NSLocalizedString("Distraction-Free Writing", comment: "View menu item."),
                               action: #selector(MPDocument.toggleDistractionFree(_:)), keyEquivalent: "d")
        paper.keyEquivalentModifierMask = [.command, .shift]
        viewMenu.addItem(paper)
        viewMenu.addItem(parent)
    }

    @objc func changeWindowAppearance(_ sender: NSMenuItem) {
        guard let mode = sender.representedObject as? String else { return }
        preferences.windowAppearance = mode
        applyAppAppearance()
        // Open windows re-apply it (and, in match mode, take the theme colour).
        NotificationCenter.default.post(
            name: NSNotification.Name(MPDidRequestEditorSetupNotification), object: self,
            userInfo: [MPDidRequestEditorSetupNotificationKeyName: "windowAppearance"])
    }

    /// The app's own menus follow forced light/dark at once. In match mode each window decides from its
    /// theme when it sets up, so nothing is forced before a document exists.
    private func applyAppAppearance() {
        let mode = MPWindowAppearance.current
        if mode != .match {
            NSApp.appearance = mode.appearance(themeIsLight: true)
        }
    }

    // MARK: - Private

    private func copyFiles() {
        let manager = FileManager.default
        let root = MPDataDirectory(nil) as String
        if !manager.fileExists(atPath: root) {
            try? manager.createDirectory(atPath: root, withIntermediateDirectories: true, attributes: nil)
        }

        let bundle = Bundle.main
        for key in [kMPStylesDirectoryName, kMPThemesDirectoryName] {
            guard let dirSource = bundle.url(forResource: key, withExtension: "") else { continue }
            let dirTarget = URL(fileURLWithPath: MPDataDirectory(key as NSString) as String)

            // If the directory doesn't exist, just copy the whole thing.
            if !manager.fileExists(atPath: dirTarget.path) {
                try? manager.copyItem(at: dirSource, to: dirTarget)
                continue
            }

            // Check for existence of each file and copy if it's not there.
            let contents = (try? manager.contentsOfDirectory(
                at: dirSource, includingPropertiesForKeys: nil, options: [])) ?? []
            for fileSource in contents {
                let name = fileSource.lastPathComponent
                let fileTarget = dirTarget.appendingPathComponent(name)
                if !manager.fileExists(atPath: fileTarget.path) {
                    try? manager.copyItem(at: fileSource, to: fileTarget)
                }
            }
        }
    }

    /// Set while the app is quitting: the documents then close one by one, which must not shrink the session.
    private var sessionFrozen = false

    /// Writes down what is open: the path of every saved document and the draft of every untitled one.
    /// Called while working too, so a crash or power loss still leaves a session to come back to.
    func snapshotSession() {
        guard !sessionFrozen else { return }
        // The help and contribute pages live in the temporary directory; they are not worth reopening.
        let temporary = FileManager.default.temporaryDirectory.resolvingSymlinksInPath().path
        var entries: [[String: String]] = []
        for document in NSDocumentController.shared.documents {
            if let url = document.fileURL {
                if !url.resolvingSymlinksInPath().path.hasPrefix(temporary) { entries.append(["path": url.path]) }
            } else if let document = document as? MPDocument, let name = document.draftName {
                entries.append(["draft": name])
            }
        }
        UserDefaults.standard.set(entries, forKey: Self.openDocumentsKey)
    }

    /// Takes the final snapshot when quitting: untitled documents are saved as drafts and marked clean,
    /// so quitting does not ask. Returns those documents, in case the quit is cancelled.
    func rememberOpenDocuments() -> [NSDocument] {
        var cleared: [NSDocument] = []
        for case let document as MPDocument in NSDocumentController.shared.documents where MPDraftStore.save(document) {
            document.updateChangeCount(.changeCleared)
            cleared.append(document)
        }
        snapshotSession()
        sessionFrozen = true
        return cleared
    }

    /// The quit was cancelled: the session follows the documents again.
    func quitWasCancelled() {
        sessionFrozen = false
        snapshotSession()
    }

    /// Opens what was open when the app was last quit. Returns whether anything was opened.
    @discardableResult
    private func restoreOpenDocuments() -> Bool {
        guard !sessionRestored else { return false }
        sessionRestored = true
        let c = NSDocumentController.shared
        var opened = false
        let entries = UserDefaults.standard.array(forKey: Self.openDocumentsKey) as? [[String: String]] ?? []
        for entry in entries {
            if let path = entry["path"], FileManager.default.fileExists(atPath: path) {
                c.openDocument(withContentsOf: URL(fileURLWithPath: path), display: true) { _, _, _ in }
                opened = true
            } else if let name = entry["draft"], let text = MPDraftStore.text(named: name),
                      let document = try? c.openUntitledDocumentAndDisplay(true) as? MPDocument {
                document.markdown = text
                document.draftName = name
                document.updateChangeCount(.changeDone)
                opened = true
            }
        }
        return opened
    }

    private func openPendingFiles() {
        let c = NSDocumentController.shared

        for path in (preferences.filesToOpen as? [String]) ?? [] {
            let url = URL(fileURLWithPath: path)
            if (try? url.checkResourceIsReachable()) == true {
                c.openDocument(withContentsOf: url, display: true) { _, _, _ in }
            } else {
                _ = try? c.createNewEmptyDocument(forURL: url, display: true)
            }
        }

        preferences.filesToOpen = nil
        preferences.synchronize()
    }

    private func openPendingPipedContent() {
        let c = NSDocumentController.shared

        if let pipedPath = preferences.pipedContentFileToOpen {
            let pipedContentFileToOpenURL = URL(fileURLWithPath: pipedPath as String)
            let pipedContentString = try? NSString(contentsOf: pipedContentFileToOpenURL,
                                                   encoding: String.Encoding.utf8.rawValue)

            var document: MPDocument?
            var openDocumentFailed = false
            do {
                document = try c.openUntitledDocumentAndDisplay(true) as? MPDocument
            } catch {
                openDocumentFailed = true
            }

            if let document, !openDocumentFailed, let pipedContentString {
                document.markdown = pipedContentString as String
            }

            preferences.pipedContentFileToOpen = nil
            preferences.synchronize()
        }
    }

    // MARK: - Notification handler

    @objc private func showFirstLaunchTips() {
        showHelp(nil)
        showContributing(nil)
    }
}


extension MPMainController: NSMenuItemValidation {
    /// Puts the check mark on the current View > Appearance mode.
    func validateMenuItem(_ item: NSMenuItem) -> Bool {
        if item.action == #selector(changeWindowAppearance(_:)) {
            item.state = (item.representedObject as? String) == MPWindowAppearance.current.rawValue ? .on : .off
        }
        return true
    }
}

/// The text of untitled documents, kept in Application Support. Drafts are only ever written, never
/// deleted by the app, so nothing typed in an untitled document is lost.
enum MPDraftStore {
    private static var directory: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return base.appendingPathComponent(Bundle.main.bundleIdentifier ?? "MacDown Refresh").appendingPathComponent("Drafts")
    }

    /// Writes the text of an untitled document to its draft file. False when there was nothing to keep.
    @MainActor
    static func save(_ document: MPDocument) -> Bool {
        guard document.fileURL == nil, let text = document.markdown, !text.isEmpty else { return false }
        if document.draftName == nil {
            let stamp = ISO8601DateFormatter().string(from: Date()).replacingOccurrences(of: ":", with: "-")
            document.draftName = "draft-\(stamp)-\(UUID().uuidString.prefix(6)).md"
        }
        let manager = FileManager.default
        try? manager.createDirectory(at: directory, withIntermediateDirectories: true)
        return (try? text.write(to: directory.appendingPathComponent(document.draftName!), atomically: true, encoding: .utf8)) != nil
    }

    /// Saves the draft a moment after the last keystroke, so a crash loses at most a second or two.
    @MainActor
    static func scheduleSave(_ document: MPDocument) {
        guard document.fileURL == nil else { return }
        document.draftSaveItem?.cancel()
        let item = DispatchWorkItem { [weak document] in
            MainActor.assumeIsolated {
                guard let document, MPDraftStore.save(document) else { return }
                (NSApp.delegate as? MPMainController)?.snapshotSession()
            }
        }
        document.draftSaveItem = item
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5, execute: item)
    }

    static func text(named name: String) -> String? {
        try? String(contentsOf: directory.appendingPathComponent(name), encoding: .utf8)
    }
}

/// Quitting asks about unsaved documents before the app delegate hears about it, so the session is
/// remembered here first. Untitled documents are kept in the session, so they do not need that question.
@objc(MPApplication)
final class MPApplication: NSApplication {
    override func terminate(_ sender: Any?) {
        let kept = (delegate as? MPMainController)?.rememberOpenDocuments() ?? []
        super.terminate(sender)
        // Only reached when quitting was cancelled (another document asked and the user said no).
        kept.forEach { $0.updateChangeCount(.changeDone) }
        (delegate as? MPMainController)?.quitWasCancelled()
    }

    /// Quit from the Dock, a script or the system closes the documents (through the scripting `quit`
    /// command) before it terminates, so the session has to be taken here as well.
    @objc(handleQuitScriptCommand:)
    func handleQuitScriptCommand(_ command: NSScriptCommand) {
        let kept = (delegate as? MPMainController)?.rememberOpenDocuments() ?? []
        let selector = NSSelectorFromString("handleQuitScriptCommand:")
        if let method = class_getInstanceMethod(NSApplication.self, selector) {
            typealias Quit = @convention(c) (AnyObject, Selector, NSScriptCommand) -> Void
            unsafeBitCast(method_getImplementation(method), to: Quit.self)(self, selector, command)
        }
        kept.forEach { $0.updateChangeCount(.changeDone) }
        (delegate as? MPMainController)?.quitWasCancelled()
    }
}
