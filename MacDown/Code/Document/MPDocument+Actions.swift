//
//  MPDocument+Actions.swift
//  MacDown
//
//  The IBActions, export and link handling of MPDocument
//  (Swift port of the corresponding parts of MPDocument.m).
//

import AppKit
import WebKit

private let kOpenFailAlertInformative = NSLocalizedString(
    "Please check the path of your link is correct. Turn on \u{201C}Automatically create link targets\u{201D} If you want MacDown to create nonexistent link targets for you.",
    comment: "preview navigation error information")

private let kAutoCreateFailAlertInformative = NSLocalizedString(
    "MacDown can\u{2019}t create a file for the clicked link because the current file is not saved anywhere yet. Save the current file somewhere to enable this feature.",
    comment: "preview navigation error information")

extension MPDocument {

    // MARK: - IBAction

    @IBAction func copyHtml(_ sender: Any?) {
        // Dis-select things in WebView so that it's more obvious we're NOT
        // respecting the selection range.
        preview?.setSelectedDOMRange(nil, affinity: .upstream)
        performAfterRender {
            let pasteboard = NSPasteboard.general
            pasteboard.clearContents()
            if let html = self.renderer?.currentHtml() {
                pasteboard.writeObjects([html as NSString])
            }
        }
    }

    @IBAction func exportHtmlAgain(_ sender: Any?) {
        if let operation = lastHtmlExportOperation {
            operation()
        }
    }

    @IBAction func exportPdfAgain(_ sender: Any?) {
        if let operation = lastPdfExportOperation {
            operation()
        }
    }

    @IBAction func exportHtml(_ sender: Any?) {
        let panel = NSSavePanel()
        panel.allowedFileTypes = ["html"]
        panel.nameFieldStringValue = presumedFileName

        let controller = MPExportPanelAccessoryViewController()
        controller.isStylesIncluded = (preferences.htmlStyleName as String?) != nil
        controller.isHighlightingIncluded = preferences.htmlSyntaxHighlighting
        panel.accessoryView = controller.view

        guard let w = windowForSheet else { return }
        panel.beginSheetModal(for: w) { result in
            if result != .OK {
                return
            }
            let styles = controller.isStylesIncluded
            let highlighting = controller.isHighlightingIncluded
            let exportURL = panel.url
            self.lastHtmlExportOperation = { [weak weakSelf = self] in
                weakSelf?.performAfterRender {
                    let html = weakSelf?.renderer?.htmlForExport(withStyles: styles, highlighting: highlighting)
                    if let html, let exportURL {
                        try? html.write(to: exportURL, atomically: false, encoding: .utf8)
                    }
                }
            }
            self.lastHtmlExportOperation?()
        }
    }

    @IBAction func exportPdf(_ sender: Any?) {
        let panel = NSSavePanel()
        panel.allowedFileTypes = ["pdf"]
        panel.nameFieldStringValue = presumedFileName

        var w: NSWindow? = nil
        let windowControllers = self.windowControllers
        if windowControllers.count > 0 {
            w = windowControllers[0].window
        }

        guard let w else { return }
        panel.beginSheetModal(for: w) { result in
            if result != .OK {
                return
            }

            let url = panel.url
            self.lastPdfExportOperation = { [weak weakSelf = self] in
                weakSelf?.performAfterRender {
                    var settings: [NSPrintInfo.AttributeKey: Any] = [
                        .jobDisposition: NSPrintInfo.JobDisposition.save.rawValue,
                    ]
                    if let url { settings[.jobSavingURL] = url }
                    weakSelf?.print(withSettings: settings, showPrintPanel: false,
                                    delegate: nil, didPrint: nil, contextInfo: nil)
                }
            }
            self.lastPdfExportOperation?()
        }
    }

    @IBAction func convertToH1(_ sender: Any?) {
        editor?.makeHeaderForSelectedLines(withLevel: 1)
    }

    @IBAction func convertToH2(_ sender: Any?) {
        editor?.makeHeaderForSelectedLines(withLevel: 2)
    }

    @IBAction func convertToH3(_ sender: Any?) {
        editor?.makeHeaderForSelectedLines(withLevel: 3)
    }

    @IBAction func convertToH4(_ sender: Any?) {
        editor?.makeHeaderForSelectedLines(withLevel: 4)
    }

    @IBAction func convertToH5(_ sender: Any?) {
        editor?.makeHeaderForSelectedLines(withLevel: 5)
    }

    @IBAction func convertToH6(_ sender: Any?) {
        editor?.makeHeaderForSelectedLines(withLevel: 6)
    }

    @IBAction func convertToParagraph(_ sender: Any?) {
        editor?.makeHeaderForSelectedLines(withLevel: 0)
    }

    @IBAction func toggleStrong(_ sender: Any?) {
        _ = editor?.toggle(forMarkupPrefix: "**", suffix: "**")
    }

    @IBAction func toggleEmphasis(_ sender: Any?) {
        _ = editor?.toggle(forMarkupPrefix: "*", suffix: "*")
    }

    @IBAction func toggleInlineCode(_ sender: Any?) {
        _ = editor?.toggle(forMarkupPrefix: "`", suffix: "`")
    }

    @IBAction func toggleStrikethrough(_ sender: Any?) {
        _ = editor?.toggle(forMarkupPrefix: "~~", suffix: "~~")
    }

    @IBAction func toggleUnderline(_ sender: Any?) {
        _ = editor?.toggle(forMarkupPrefix: "_", suffix: "_")
    }

    @IBAction func toggleHighlight(_ sender: Any?) {
        _ = editor?.toggle(forMarkupPrefix: "==", suffix: "==")
    }

    @IBAction func toggleComment(_ sender: Any?) {
        _ = editor?.toggle(forMarkupPrefix: "<!--", suffix: "-->")
    }

    @IBAction func toggleLink(_ sender: Any?) {
        toggleLinkOrImage(prefix: "[")
    }

    @IBAction func toggleImage(_ sender: Any?) {
        toggleLinkOrImage(prefix: "![")
    }

    // toggleLink: and toggleImage: were identical apart from the prefix.
    private func toggleLinkOrImage(prefix: String) {
        guard let editor else { return }
        let inserted = editor.toggle(forMarkupPrefix: prefix, suffix: "]()")
        if !inserted {
            return
        }

        var selectedRange = editor.selectedRange()
        let location = selectedRange.location + selectedRange.length + 2
        selectedRange = NSRange(location: location, length: 0)

        let pb = NSPasteboard.general
        let url = pb.url(forType: .string)?.absoluteString
        if let url {
            editor.insertText(url, replacementRange: selectedRange)
            selectedRange.length = (url as NSString).length
        }
        editor.setSelectedRange(selectedRange)
    }

    @IBAction func toggleOrderedList(_ sender: Any?) {
        editor?.toggleBlock(withPattern: "^[0-9]+ \\S", prefix: "1. ")
    }

    @IBAction func toggleUnorderedList(_ sender: Any?) {
        let marker = preferences.editorUnorderedListMarker
        editor?.toggleBlock(withPattern: "^[\\*\\+-] \\S", prefix: marker)
    }

    @IBAction func toggleBlockquote(_ sender: Any?) {
        editor?.toggleBlock(withPattern: "^> \\S", prefix: "> ")
    }

    @IBAction func indent(_ sender: Any?) {
        var padding = "\t"
        if preferences.editorConvertTabs {
            padding = "    "
        }
        editor?.indentSelectedLines(withPadding: padding)
    }

    @IBAction func unindent(_ sender: Any?) {
        editor?.unindentSelectedLines()
    }

    @IBAction func insertNewParagraph(_ sender: Any?) {
        guard let editor else { return }
        let range = editor.selectedRange()
        let location = range.location
        let length = range.length
        let content = editor.string as NSString
        // NSUInteger arithmetic, as in the original (location + length - 1 may wrap).
        let newlineBefore = content.locationOfFirstNewline(before: UInt(location))
        let newlineAfter = content.locationOfFirstNewline(after: UInt(location) &+ UInt(length) &- 1)

        // If we are on an empty line, treat as normal return key; otherwise insert
        // two newlines.
        if UInt(location) == UInt(bitPattern: newlineBefore &+ 1) && UInt(location) == newlineAfter {
            editor.insertNewline(self)
        } else {
            editor.insertText("\n\n", replacementRange: editor.selectedRange())
        }
    }

    @IBAction func setEditorOneQuarter(_ sender: Any?) {
        setSplitViewDividerLocation(0.25)
    }

    @IBAction func setEditorThreeQuarters(_ sender: Any?) {
        setSplitViewDividerLocation(0.75)
    }

    @IBAction func setEqualSplit(_ sender: Any?) {
        setSplitViewDividerLocation(0.5)
    }

    @IBAction func toggleToolbar(_ sender: Any?) {
        windowForSheet?.toggleToolbarShown(sender)
    }

    @IBAction func togglePreviewPane(_ sender: Any?) {
        toggleSplitterCollapsingEditorPane(false)
    }

    @IBAction func toggleEditorPane(_ sender: Any?) {
        toggleSplitterCollapsingEditorPane(true)
    }

    @IBAction func render(_ sender: Any?) {
        renderer?.parseAndRenderLater()
    }

    @IBAction func zoomIn(_ sender: Any?) {
        let currentFont = preferences.editorBaseFont
        let newFont = currentFont.flatMap { NSFont(name: $0.fontName, size: $0.pointSize + 1.0) }
        preferences.editorBaseFont = newFont
        scaleWebview()
    }

    @IBAction func zoomOut(_ sender: Any?) {
        let currentFont = preferences.editorBaseFont
        let newFont = currentFont.flatMap { NSFont(name: $0.fontName, size: MPMAX($0.pointSize - 1.0, 8.0)) }
        preferences.editorBaseFont = newFont
        scaleWebview()
    }

    // MARK: - Private

    func toggleSplitterCollapsingEditorPane(_ forEditorPane: Bool) {
        let isVisible = forEditorPane ? editorVisible : previewVisible
        let editorOnRight = preferences.editorOnRight

        let targetRatio: Float = ((forEditorPane == editorOnRight) ? 1.0 : 0.0)

        if isVisible {
            let oldRatio = splitView.dividerLocation
            if oldRatio != 0.0 && oldRatio != 1.0 {
                // We don't want to save these values, since they are meaningless.
                // The user should be able to switch between 100% editor and 100%
                // preview without losing the old ratio.
                previousSplitRatio = oldRatio
            }
            setSplitViewDividerLocation(CGFloat(targetRatio))
        } else {
            // We have an inconsistency here, let's just go back to 0.5,
            // otherwise nothing will happen
            if previousSplitRatio < 0.0 {
                previousSplitRatio = 0.5
            }

            setSplitViewDividerLocation(previousSplitRatio)
        }
    }

    func performAfterRender(_ handler: @escaping () -> Void) {
        // If the preview is hidden, the HTML are not updating on text change.
        // Perform one extra rendering so that the HTML is up to date, and do the
        // action in the rendering callback.
        if !needsHtml {
            renderCompletionHandler = handler
            renderer?.parseAndRenderNow()
            return
        }

        // Otherwise, proceed with fresh buffer.
        handler()
    }

    func setSplitViewDividerLocation(_ ratio: CGFloat) {
        let wasVisible = previewVisible
        splitView.dividerLocation = ratio
        if !wasVisible && previewVisible && !preferences.markdownManualRender {
            renderer?.parseAndRenderNow()
        }
        setupEditor("editorHorizontalInset")
    }

    @objc var presumedFileName: String {
        if let fileURL {
            return ((fileURL.lastPathComponent as NSString).deletingPathExtension)
        }

        var title: String? = nil
        let string = (editor?.string ?? "") as NSString
        if preferences.htmlDetectFrontMatter {
            let frontMatter = string.frontMatter(nil) as? NSDictionary
            title = (frontMatter?["title"] as? NSObject)?.description
        }
        if let title {
            return title
        }

        title = string.title()
        guard var title else {
            return NSLocalizedString("Untitled", comment: "default filename if no title can be determined")
        }

        let regex = MPDocument.presumedFileNameRegex
        let range = NSRange(location: 0, length: (title as NSString).length)
        title = regex.stringByReplacingMatches(in: title, options: [], range: range, withTemplate: "-")
        return title
    }

    static let presumedFileNameRegex = try! NSRegularExpression(pattern: "[/|:]", options: [])

    func updateWordCount() {
        if let count = preview?.mainFrame.domDocument?.textCount {
            totalWords = UInt(count.words)
            totalCharacters = UInt(count.characters)
            totalCharactersNoSpaces = UInt(count.characterWithoutSpaces)
        } else {
            totalWords = 0
            totalCharacters = 0
            totalCharactersNoSpaces = 0
        }

        if isPreviewReady {
            wordCountWidget?.isEnabled = true
        }
    }

    func isCurrentBaseUrl(_ another: URL?) -> Bool {
        let mine = (currentBaseUrl as NSURL?)?.absoluteBaseURLString
        let theirs = (another as NSURL?)?.absoluteBaseURLString
        return mine == theirs
    }

    func openOrCreateFile(for url: URL) {
        var url = url
        // Simply open the file if it is not local, or exists already.
        let file = url.isFileURL
        var reachable = !file || ((try? url.checkResourceIsReachable()) ?? false)

        // If the file is local but doesn't exist, check if a file with
        // the .md extension exists.
        if file && !reachable && url.pathExtension == "" {
            let markdownURL = url.appendingPathExtension("md")
            if (try? markdownURL.checkResourceIsReachable()) ?? false {
                reachable = true
                url = markdownURL
            }
        }

        if reachable {
            NSWorkspace.shared.open(url)
            return
        }

        // Show an error if the user doesn't want us to create it automatically.
        if !preferences.createFileForLinkTarget {
            let alert = NSAlert()
            let template = NSLocalizedString("File not found at path:\n%@",
                                             comment: "preview navigation error message")
            alert.messageText = String(format: template, url.path)
            alert.informativeText = kOpenFailAlertInformative
            alert.runModal()
            return
        }

        // We can only create a file if the current file is saved. (Why?)
        if fileURL == nil {
            let alert = NSAlert()
            let template = NSLocalizedString("Can\u{2019}t create file:\n%@",
                                             comment: "preview navigation error message")
            alert.messageText = String(format: template, url.lastPathComponent)
            alert.informativeText = kAutoCreateFailAlertInformative
            alert.runModal()
        }

        // Try to created the file.
        let controller = NSDocumentController.shared

        do {
            _ = try controller.createNewEmptyDocument(for: url, display: true)
        } catch {
            let alert = NSAlert()
            var template = NSLocalizedString("Can\u{2019}t create file:\n%@",
                                             comment: "preview navigation error message")
            alert.messageText = String(format: template, url.lastPathComponent)
            template = NSLocalizedString("An error occurred while creating the file:\n%@",
                                         comment: "preview navigation error information")
            alert.informativeText = String(format: template, error.localizedDescription)
            alert.runModal()
        }
    }
}
