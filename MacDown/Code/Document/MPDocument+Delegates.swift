//
//  MPDocument+Delegates.swift
//  MacDown
//
//  The delegate, data source, notification and KVO methods of MPDocument
//  (Swift port of the corresponding parts of MPDocument.m).
//

import AppKit
import WebKit

// MARK: - Preview loading

/// The block that is run when the preview has finished loading (and MathJax, if on).
@MainActor
func MPGetPreviewLoadingCompletionHandler(_ doc: MPDocument) -> @MainActor () -> Void {
    return { [weak weakObj = doc] in
        // With a nil document everything below was a message to nil.
        guard let weakObj else { return }
        let webView = weakObj.preview
        let window = webView?.window
        MPSynchronized(window) {
            if let window, window.isFlushWindowDisabled {
                window.enableFlushing()
            }
        }
        weakObj.scaleWebview()
        if weakObj.preferences.editorSyncScrolling {
            weakObj.updateHeaderLocations()
            weakObj.syncScrollers()
        } else {
            if let contentView = weakObj.previewScrollView?.contentView {
                var bounds = contentView.bounds
                bounds.origin.y = weakObj.lastPreviewScrollTop
                contentView.bounds = bounds
            }
        }
    }
}

extension MPDocument {

    // MARK: - NSSplitViewDelegate

    func splitViewDidResizeSubviews(_ notification: Notification) {
        redrawDivider()
        editor?.isEditable = editorVisible
    }

    // MARK: - NSTextViewDelegate

    func textView(_ textView: NSTextView, doCommandBy commandSelector: Selector) -> Bool {
        if commandSelector == #selector(NSResponder.insertTab(_:)) {
            return !textViewShouldInsertTab(textView)
        } else if commandSelector == #selector(NSResponder.insertBacktab(_:)) {
            return !textViewShouldInsertBacktab(textView)
        } else if commandSelector == #selector(NSResponder.insertNewline(_:)) {
            return !textViewShouldInsertNewline(textView)
        } else if commandSelector == #selector(NSResponder.deleteBackward(_:)) {
            return !textViewShouldDeleteBackward(textView)
        } else if commandSelector == #selector(NSResponder.moveToLeftEndOfLine(_:)) {
            return !textViewShouldMoveToLeftEndOfLine(textView)
        }
        return false
    }

    func textView(_ textView: NSTextView, shouldChangeTextIn range: NSRange,
                  replacementString str: String?) -> Bool {
        // Ignore if this originates from an IM marked text commit event.
        if NSIntersectionRange(textView.markedRange(), range).length != 0 {
            return true
        }

        if preferences.editorCompleteMatchingCharacters {
            let strikethrough = preferences.extensionStrikethough
            if textView.completeMatchingCharactersForText(in: range, with: str ?? "",
                                                          strikethroughEnabled: strikethrough) {
                return false
            }
        }

        // For every change, set the typing attributes
        if range.location > 0 {
            var prevRange = range
            prevRange.location -= 1
            prevRange.length = 1

            let attr = textView.attributedString().fontAttributes(in: prevRange)
            textView.typingAttributes = attr
        }

        return true
    }

    // MARK: - Fake NSTextViewDelegate

    func textViewShouldInsertTab(_ textView: NSTextView) -> Bool {
        if textView.selectedRange().length != 0 {
            indent(nil)
            return false
        } else if preferences.editorConvertTabs {
            textView.insertSpacesForTab()
            return false
        }
        return true
    }

    func textViewShouldInsertBacktab(_ textView: NSTextView) -> Bool {
        unindent(nil)
        return false
    }

    func textViewShouldInsertNewline(_ textView: NSTextView) -> Bool {
        if textView.insertMappedContent() {
            return false
        }

        let inserts = preferences.editorInsertPrefixInBlock
        if inserts && textView.completeNextListItem(preferences.editorAutoIncrementNumberedLists) {
            return false
        }
        if inserts && textView.completeNextBlockquoteLine() {
            return false
        }
        if textView.completeNextIndentedLine() {
            return false
        }
        return true
    }

    func textViewShouldDeleteBackward(_ textView: NSTextView) -> Bool {
        let selectedRange = textView.selectedRange()
        if preferences.editorCompleteMatchingCharacters {
            let location = selectedRange.location
            if textView.deleteMatchingCharacters(around: UInt(location)) {
                return false
            }
        }
        if preferences.editorConvertTabs && selectedRange.length == 0 {
            let location = selectedRange.location
            if textView.unindentForSpaces(before: UInt(location)) {
                return false
            }
        }
        return true
    }

    func textViewShouldMoveToLeftEndOfLine(_ textView: NSTextView) -> Bool {
        if !preferences.editorSmartHome {
            return true
        }
        var cur = textView.selectedRange().location
        let string = textView.string as NSString
        let location = string.locationOfFirstNonWhitespaceCharacterInLine(before: UInt(cur))
        if Int(location) == cur || cur == 0 {
            return true
        } else if cur >= string.length {
            cur = string.length - 1
        }

        // We don't want to jump rows when the line is wrapped. (#103)
        // If the line is wrapped, the target will be higher than the current glyph.
        let manager = textView.layoutManager!
        let container = textView.textContainer!
        let targetRect = manager.boundingRect(forGlyphRange: NSRange(location: Int(location), length: 1),
                                              in: container)
        let currentRect = manager.boundingRect(forGlyphRange: NSRange(location: cur, length: 1),
                                               in: container)
        if targetRect.origin.y != currentRect.origin.y {
            return true
        }

        textView.setSelectedRange(NSRange(location: Int(location), length: 0))
        return false
    }

    // MARK: - WebResourceLoadDelegate

    func webView(_ sender: WebView!, resource identifier: Any!, willSend request: URLRequest!,
                 redirectResponse: URLResponse!, from dataSource: WebDataSource!) -> URLRequest! {
        var request: URLRequest = request

        if request.url?.lastPathComponent == "MathJax.js" {
            let origComps = NSURLComponents(url: request.url!, resolvingAgainstBaseURL: true)
            let updatedComps = NSURLComponents(
                url: Bundle.main.url(forResource: "MathJax", withExtension: "js", subdirectory: "MathJax")!,
                resolvingAgainstBaseURL: false)
            updatedComps?.queryItems = origComps?.queryItems

            request = URLRequest(url: updatedComps!.url!)
        }

        return request
    }

    // MARK: - WebFrameLoadDelegate

    func webView(_ sender: WebView!, didCommitLoadFor frame: WebFrame!) {
        let window = sender.window
        MPSynchronized(window) {
            if let window, !window.isFlushWindowDisabled {
                window.disableFlushing()
            }
        }

        // If MathJax is off, the on-completion callback will be invoked directly
        // when loading is done (in -webView:didFinishLoadForFrame:).
        if preferences.htmlMathJax {
            let listener = MPMathJaxListener()
            listener.addCallback(MPGetPreviewLoadingCompletionHandler(self), forKey: "End")
            sender.windowScriptObject.setValue(listener, forKey: "MathJaxListener")
        }
    }

    func webView(_ sender: WebView!, didFinishLoadFor frame: WebFrame!) {
        // If MathJax is on, the on-completion callback will be invoked by the
        // JavaScript handler injected in -webView:didCommitLoadForFrame:.
        if !preferences.htmlMathJax {
            let callback = MPGetPreviewLoadingCompletionHandler(self)
            OperationQueue.main.addOperation {
                MainActor.assumeIsolated { callback() }
            }
        }

        isPreviewReady = true

        updatePreviewBackground()

        // Update word count
        if preferences.editorShowWordCount {
            updateWordCount()
        }

        // Delayed execution of post-render actions
        if let handler = renderCompletionHandler {
            handler()
            renderCompletionHandler = nil
        }

        alreadyRenderingInWeb = false

        if renderToWebPending {
            renderer?.parseAndRenderNow()
        }

        renderToWebPending = false
    }

    func webView(_ sender: WebView!, didFailLoadWithError error: (any Error)!, for frame: WebFrame!) {
        self.webView(sender, didFinishLoadFor: frame)

        alreadyRenderingInWeb = false

        if renderToWebPending {
            renderer?.parseAndRenderNow()
        }

        renderToWebPending = false
    }

    // MARK: - WebPolicyDelegate

    func webView(_ webView: WebView!, decidePolicyForNavigationAction actionInformation: [AnyHashable: Any]!,
                 request: URLRequest!, frame: WebFrame!, decisionListener listener: (any WebPolicyDecisionListener)!) {
        let type = (actionInformation[WebActionNavigationTypeKey] as? NSNumber)?.intValue
        if type == Int(WebNavigationType.linkClicked.rawValue) {
            // If the target is exactly as the current one, ignore.
            if let current = currentBaseUrl, (current as NSURL).isEqual(request.url) {
                listener.ignore()
                return
            }
            // If this is a different page, intercept and handle ourselves.
            else if !isCurrentBaseUrl(request.url) {
                listener.ignore()
                openOrCreateFile(for: request.url!)
                return
            }
            // Otherwise this is somewhere else on the same page. Jump there.
        }
        listener.use()
    }

    // MARK: - WebEditingDelegate

    func webView(_ webView: WebView!, doCommandBy selector: Selector!) -> Bool {
        if selector == #selector(NSText.copy(_:)) {
            let html = webView.selectedDOMRange?.markupString

            // Inject the HTML content later so that it doesn't get cleared during
            // the native copy operation.
            OperationQueue.main.addOperation {
                let pb = NSPasteboard.general
                if pb.string(forType: NSPasteboard.PasteboardType("public.html")) == nil,
                   let html {
                    pb.setString(html, forType: NSPasteboard.PasteboardType("public.html"))
                }
            }
        }
        return false
    }

    // MARK: - WebUIDelegate

    @objc(webView:dragDestinationActionMaskForDraggingInfo:)
    func webView(_ webView: WebView!, dragDestinationActionMaskForDragging info: (any NSDraggingInfo)!) -> Int {
        return 0   // WebDragDestinationActionNone
    }

    // MARK: - MPRendererDataSource

    func rendererLoading() -> Bool {
        return preview.isLoading
    }

    func rendererMarkdown(_ renderer: MPRenderer!) -> String! {
        return editor?.string
    }

    func rendererHTMLTitle(_ renderer: MPRenderer!) -> String! {
        let n = (fileURL?.lastPathComponent as NSString?)?.deletingPathExtension
        return n ?? ""
    }

    // MARK: - MPRendererDelegate

    // The preference-backed methods are nonisolated: MPRenderer calls some of them from its
    // background parse queue (-parseMarkdown:).

    nonisolated func rendererExtensions(_ renderer: MPRenderer!) -> Int32 {
        return preferences.extensionFlags
    }

    nonisolated func rendererHasSmartyPants(_ renderer: MPRenderer!) -> Bool {
        return preferences.extensionSmartyPants
    }

    nonisolated func rendererRendersTOC(_ renderer: MPRenderer!) -> Bool {
        return preferences.htmlRendersTOC
    }

    nonisolated func rendererStyleName(_ renderer: MPRenderer!) -> String! {
        return MPPreviewStyle.resolvedStyleName(forPreference: preferences.htmlStyleName as String?,
                                                editorTheme: preferences.editorStyleName as String?)
    }

    nonisolated func rendererDetectsFrontMatter(_ renderer: MPRenderer!) -> Bool {
        return preferences.htmlDetectFrontMatter
    }

    nonisolated func rendererHasSyntaxHighlighting(_ renderer: MPRenderer!) -> Bool {
        return preferences.htmlSyntaxHighlighting
    }

    nonisolated func rendererHasMermaid(_ renderer: MPRenderer!) -> Bool {
        return preferences.htmlMermaid
    }

    nonisolated func rendererHasGraphviz(_ renderer: MPRenderer!) -> Bool {
        return preferences.htmlGraphviz
    }

    nonisolated func rendererHasWavedrom(_ renderer: MPRenderer!) -> Bool {
        return preferences.htmlWavedrom
    }

    nonisolated func rendererCodeBlockAccesory(_ renderer: MPRenderer!) -> MPCodeBlockAccessoryType {
        return MPCodeBlockAccessoryType(rawValue: UInt(bitPattern: preferences.htmlCodeBlockAccessory)) ?? .none
    }

    nonisolated func rendererHasMathJax(_ renderer: MPRenderer!) -> Bool {
        return preferences.htmlMathJax
    }

    nonisolated func rendererHighlightingThemeName(_ renderer: MPRenderer!) -> String! {
        return preferences.htmlHighlightingThemeName as String?
    }

    func renderer(_ renderer: MPRenderer!, didProduceHTMLOutput html: String!) {
        if alreadyRenderingInWeb {
            renderToWebPending = true
            return
        }

        if printing {
            return
        }

        alreadyRenderingInWeb = true

        var baseUrl: URL? = fileURL
        if baseUrl == nil {   // Unsaved doument; just use the default URL.
            baseUrl = preferences.htmlDefaultDirectoryUrl as URL?
        }

        manualRender = preferences.markdownManualRender

        // (The original has a disabled `#if 0` block here that replaced the DOM
        // instead of reloading; see MPDocument.m in the history.)

        // Reload the page if there's not valid tree to work with.
        preview.mainFrame.loadHTMLString(html, baseURL: baseUrl)
        currentBaseUrl = baseUrl
    }

    // MARK: - Notification handler

    @objc func editorTextDidChange(_ notification: Notification) {
        if needsHtml {
            renderer?.parseAndRenderLater()
        }
        MPDraftStore.scheduleSave(self)
    }

    // NSUserDefaultsDidChangeNotification is posted on whichever thread changed a default, and
    // the Objective-C handler ran right there. Swift traps when a main-actor method is entered
    // off the main thread, so such calls are moved to the main thread (the usual case runs inline).
    @objc nonisolated func userDefaultsDidChange(_ notification: Notification) {
        if Thread.isMainThread {
            MainActor.assumeIsolated { self.handleUserDefaultsDidChange() }
        } else {
            DispatchQueue.main.async {
                MainActor.assumeIsolated { self.handleUserDefaultsDidChange() }
            }
        }
    }

    func handleUserDefaultsDidChange() {
        let renderer = self.renderer

        // Force update if we're switching from manual to auto, or renderer settings
        // changed.
        let rendererFlags = preferences.rendererFlags
        if (!preferences.markdownManualRender && manualRender)
            || (renderer?.rendererFlags ?? 0) != rendererFlags {
            renderer?.rendererFlags = rendererFlags
            renderer?.parseAndRenderLater()
        } else {
            renderer?.parseIfPreferencesChanged()
            renderer?.renderIfPreferencesChanged()
        }
    }

    @objc func editorFrameDidChange(_ notification: Notification) {
        if preferences.editorWidthLimited || paperModeActive {
            adjustEditorInsets()
        }
    }

    @objc func willStartLiveScroll(_ notification: Notification) {
        updateHeaderLocations()
        inLiveScroll = true
    }

    @objc func didEndLiveScroll(_ notification: Notification) {
        inLiveScroll = false
    }

    @objc func editorBoundsDidChange(_ notification: Notification) {
        if !shouldHandleBoundsChange {
            return
        }

        if preferences.editorSyncScrolling {
            MPSynchronized(self) {
                shouldHandleBoundsChange = false
                if !inLiveScroll {
                    updateHeaderLocations()
                }

                syncScrollers()
                shouldHandleBoundsChange = true
            }
        }
    }

    @objc func didRequestEditorReload(_ notification: Notification) {
        let key = notification.userInfo?[MPDidRequestEditorSetupNotificationKeyName] as? String
        setupEditor(key)
    }

    @objc func didRequestPreviewReload(_ notification: Notification) {
        render(nil)
    }

    @objc func previewDidLiveScroll(_ notification: Notification) {
        if let contentView = previewScrollView?.contentView {
            lastPreviewScrollTop = contentView.bounds.origin.y
        }
    }

    // MARK: - KVO

    nonisolated override func observeValue(forKeyPath keyPath: String?, of object: Any?,
                                           change: [NSKeyValueChangeKey: Any]?,
                                           context: UnsafeMutableRawPointer?) {
        // KVO notifications for these key paths are always delivered on the main thread.
        nonisolated(unsafe) let object = object
        nonisolated(unsafe) let change = change
        MainActor.assumeIsolated {
            if let object = object as AnyObject?, object === self.editor {
                if !(self.highlighter?.isActive ?? false) {
                    return
                }
                let value = change?[.newKey]
                let preferenceKey = MPEditorPreferenceKeyWithValueKey(keyPath)
                let defaults = UserDefaults.standard
                defaults.set(value, forKey: preferenceKey)
            } else if let object = object as AnyObject?, object === UserDefaults.standard {
                if self.highlighter?.isActive ?? false {
                    self.setupEditor(keyPath)
                }
                self.redrawDivider()
            }
        }
    }
}
