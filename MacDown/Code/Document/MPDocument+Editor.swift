//
//  MPDocument+Editor.swift
//  MacDown
//
//  Editor setup, preview scaling and scroll synchronisation of MPDocument
//  (Swift port of the corresponding parts of MPDocument.m).
//

import AppKit
import WebKit
import JavaScriptCore

extension MPDocument {

    /// Was the Objective-C category `WebView (Shortcut)`, which overrode
    /// `-[WebView enclosingScrollView]` to return the scroll view of the web content.
    /// A Swift extension cannot override, so MPDocument asks for it here instead.
    var previewScrollView: NSScrollView? {
        return preview?.mainFrame.frameView.documentView.enclosingScrollView
    }

    /// Gives the preview's scroll view the background colour of the page, so the over-scroll
    /// (rubber band) area matches the preview theme instead of showing the default white.
    /// Called after every load, because a render or a theme change reloads the page.
    func updatePreviewBackground() {
        guard let preview, let scrollView = previewScrollView else { return }
        // The theme usually styles <body>; fall back to <html> when the body is transparent.
        let script = """
            (function () {
              function color(e) { return e ? window.getComputedStyle(e).backgroundColor : ''; }
              var c = color(document.body);
              if (!c || c === 'transparent' || c === 'rgba(0, 0, 0, 0)') c = color(document.documentElement);
              return c;
            })()
            """
        let css = preview.stringByEvaluatingJavaScript(from: script)
        let color = NSColor.color(htmlName: css)
        // Fully transparent means the page has no background of its own: the web view's white shows.
        let background = (color?.alphaComponent ?? 0) > 0 ? color! : NSColor.white
        scrollView.drawsBackground = true
        scrollView.backgroundColor = background

        // The web view itself paints white outside the page (the over-scroll area). Stop it from
        // painting, and show the page colour from the view behind it instead.
        preview.drawsBackground = false
        if let container = preview.superview {
            container.wantsLayer = true
            container.layer?.backgroundColor = background.cgColor
        }
    }

    /// Applies the window appearance mode (View > Appearance): light/dark for the window and the app's
    /// menus, and, in "match" mode, the theme's colour for the title bar and toolbar.
    func applyWindowAppearance() {
        guard let window = windowForSheet else { return }
        let mode = MPWindowAppearance.current

        // Behaviour fix: with no theme applied the background is NSColor.clear, a gray-space colour
        // on which `brightnessComponent` raises. Read it in sRGB, and treat a missing or transparent
        // background like a light one.
        let background = editor.backgroundColor.usingColorSpace(.sRGB)
        let hasBackground = background != nil && background!.alphaComponent > 0
        let themeIsLight = !hasBackground || background!.brightnessComponent > 0.5

        let appearance = mode.appearance(themeIsLight: themeIsLight)
        window.appearance = appearance
        NSApp.appearance = appearance   // the app's menus and panels

        if mode.tintsWindow && hasBackground {
            window.titlebarAppearsTransparent = true
            window.backgroundColor = background!
        } else {
            window.titlebarAppearsTransparent = false
            window.backgroundColor = NSColor.windowBackgroundColor
        }
    }

    func setupEditor(_ changedKey: String?) {
        // This can run after the document was closed (it is queued from the nib load, and sent by
        // preference changes). Objective-C ignored messages to the released outlets; Swift traps on
        // them, so stop here when the document is gone.
        guard needsToUnregister, editorContainer != nil, splitView != nil,
              wordCountWidget != nil, editorPaddingBottom != nil else { return }

        highlighter?.deactivate()

        if changedKey == "windowAppearance" {
            applyWindowAppearance()
        }

        if changedKey == nil || changedKey == "extensionFootnotes" {
            var extensions = pmh_EXT_NOTES.rawValue
            if preferences.extensionFootnotes {
                extensions = pmh_EXT_NONE.rawValue
            }
            highlighter?.extensions = Int32(extensions)
        }

        if changedKey == nil || changedKey == "editorHorizontalInset"
            || changedKey == "editorVerticalInset"
            || changedKey == "editorWidthLimited"
            || changedKey == "editorMaximumWidth" {
            adjustEditorInsets()
        }

        if changedKey == nil || changedKey == "editorPaperInFullScreen"
            || changedKey == "editorShowPageBreaks" {
            editor.showsPageBreaks = preferences.editorShowPageBreaks
            updatePaperMode()
        }

        if changedKey == nil || changedKey == "editorBaseFontInfo"
            || changedKey == "editorStyleName"
            || changedKey == "editorLineSpacing" {
            let style = NSMutableParagraphStyle()
            style.lineSpacing = preferences.editorLineSpacing
            editor.defaultParagraphStyle = style.copy() as? NSParagraphStyle
            let font = preferences.editorBaseFont?.copy() as? NSFont
            if let font {
                editor.font = font
            }
            editor.textColor = nil
            editor.backgroundColor = NSColor.clear
            highlighter?.styles = nil
            highlighter?.readClearTextStylesFromTextView()

            let themeName = preferences.editorStyleName as String?
            if let themeName, !themeName.isEmpty {
                let path = MPThemePathForName(themeName as NSString)
                let themeString = MPReadFileOfPath(path)
                highlighter?.applyStyles(fromStylesheet: themeString as String) { errorMessages in
                    MainActor.assumeIsolated {
                        self.preferences.editorStyleName = nil
                    }
                }
            }

            let layer = CALayer()
            layer.backgroundColor = editor.backgroundColor.cgColor
            editorContainer.layer = layer
            editor.updateLineHighlightColor()

            applyWindowAppearance()
        }

        if changedKey == "editorBaseFontInfo" {
            scaleWebview()
        }

        if changedKey == nil || changedKey == "editorShowWordCount" {
            if preferences.editorShowWordCount {
                wordCountWidget.isHidden = false
                editorPaddingBottom.constant = 35.0
                updateWordCount()
            } else {
                wordCountWidget.isHidden = true
                editorPaddingBottom.constant = 0.0
            }
        }

        if changedKey == nil || changedKey == "editorScrollsPastEnd" {
            editor.scrollsPastEnd = preferences.editorScrollsPastEnd
            var contentRect = editor.contentRect
            if let minSize = editor.enclosingScrollView?.contentSize {
                if contentRect.size.height < minSize.height {
                    contentRect.size.height = minSize.height
                }
                if contentRect.size.width < minSize.width {
                    contentRect.size.width = minSize.width
                }
            }
            editor.frame = contentRect
        }

        if changedKey == nil {
            let contentView = editor.enclosingScrollView?.contentView
            contentView?.postsBoundsChangedNotifications = true

            let keysAndDefaults = MPEditorKeysToObserve
            let defaults = UserDefaults.standard
            for key in keysAndDefaults.keys {
                let preferenceKey = MPEditorPreferenceKeyWithValueKey(key)
                var value = defaults.object(forKey: preferenceKey)
                value = value ?? keysAndDefaults[key]
                editor.setValue(value, forKey: key)
            }
        }

        if changedKey == nil || changedKey == "editorOnRight" {
            let editorOnRight = preferences.editorOnRight
            let subviews = splitView.subviews
            if (!editorOnRight && subviews[0] === preview)
                || (editorOnRight && subviews[1] === preview) {
                splitView.swapViews()

                // Manually swapping the split ratio. NSDocument wouldn't
                // magically do this for us since we manipulated the views.
                if changedKey == nil {
                    splitView.dividerLocation = (1.0 - splitView.dividerLocation)
                }

                if !previewVisible && previousSplitRatio >= 0.0 {
                    previousSplitRatio = 1.0 - previousSplitRatio
                }

                // Need to queue this or the views won't be initialised correctly.
                // Don't really know why, but this works.
                OperationQueue.main.addOperation {
                    MainActor.assumeIsolated {
                        self.splitView.needsLayout = true
                    }
                }
            }
        }

        highlighter?.activate()
        editor.isAutomaticLinkDetectionEnabled = false
    }

    func adjustEditorInsets() {
        if paperModeActive {
            // The sheet is centred; the text column sits inside it, inside the margin.
            let sheet = min(MPEditorView.paperWidth, editor.frame.size.width)
            let x = (editor.frame.size.width - sheet) / 2 + MPEditorView.paperMargin
            editor.textContainerInset = NSSize(width: max(x, MPEditorView.paperMargin), height: MPEditorView.paperMargin)
            return
        }
        var x = preferences.editorHorizontalInset
        let y = preferences.editorVerticalInset
        if preferences.editorWidthLimited {
            let editorWidth = editor.frame.size.width
            let maxWidth = preferences.editorMaximumWidth
            if editorWidth > 2 * x + maxWidth {
                x = (editorWidth - maxWidth) * 0.45
            }
            // We tend to expect things in an editor to shift to left a bit.
            // Hence the 0.45 instead of 0.5 (which whould feel a bit too much).
        }
        editor.textContainerInset = NSSize(width: x, height: y)
    }

    func redrawDivider() {
        if !editorVisible {
            // If the editor is not visible, detect preview's background color via
            // DOM query and use it instead. This is more expensive; we should try
            // to avoid it.
            // TODO: Is it possible to cache this until the user switches the style?
            // Will need to take account of the user MODIFIES the style without
            // switching. Complicated. This will do for now.
            splitView.setDividerColor(MPGetWebViewBackgroundColor(preview))
        } else if !previewVisible {
            // If the editor is visible, match its background color.
            splitView.setDividerColor(editor.backgroundColor)
        } else {
            // If both sides are visible, draw a default "transparent" divider.
            // This works around the possibile problem of divider's color being too
            // similar to both the editor and preview and being obscured.
            splitView.setDividerColor(nil)
        }
    }

    func scaleWebview() {
        let fontSize = preferences.editorBaseFontSize
        if fontSize <= 0.0 {
            return
        }

        let defaultSize: CGFloat = 14.0
        let scale = fontSize / defaultSize

        // (The original has a disabled `#if 0` variant scaling the clip view instead:
        // "It looks fine, but selections are offset relative to the mouse cursor.")

        // Warning: this is private webkit API and NOT App Store-safe!
        preview?.setPageSizeMultiplier(Float(scale))
    }

    // MARK: - Scroll synchronisation

    func updateHeaderLocations() {
        let offset = NSMinY(previewScrollView?.contentView.bounds ?? .zero)
        var locations: [NSNumber] = []

        let script = "var arr = Array.prototype.slice.call(document.querySelectorAll(\"h1, h2, h3, h4, h5, h6, img:only-child\")); arr.map(function(n){ return n.getBoundingClientRect().top })"
        webViewHeaderLocations = preview?.mainFrame.javaScriptContext?.evaluateScript(script)?.toArray() as? [NSNumber]

        // add offset to all numbers
        for location in webViewHeaderLocations ?? [] {
            locations.append(NSNumber(value: Double(location.floatValue) + Double(offset)))
        }

        webViewHeaderLocations = locations


        // Next, cache the locations of all of the reference nodes in the editor view.
        var characterCount = 0
        let layoutManager = editor.layoutManager!
        let documentLines = (editor.string as NSString).components(separatedBy: "\n")
        locations.removeAll()

        // These are the patterns for markdown headers and images respectively. we're only going to
        // handle images that are not inline with other text/images
        let dashRegex = try? NSRegularExpression(pattern: "^([-]+)$", options: [])
        let headerRegex = try? NSRegularExpression(pattern: "^(#+)\\s", options: [])
        let imgRegex = try? NSRegularExpression(pattern: "^!\\[[^\\]]*\\]\\([^)]*\\)$", options: [])
        var previousLineHadContent = false

        // ceilf() takes (and returns) a float, hence the Float round trips.
        let editorContentHeight = CGFloat(ceilf(Float(NSHeight(editor.enclosingScrollView?.documentView?.bounds ?? .zero))))
        let editorVisibleHeight = CGFloat(ceilf(Float(NSHeight(editor.enclosingScrollView?.contentView.bounds ?? .zero))))

        // We start by splitting our document into lines, and then searching
        // line by line for headers or images.
        for lineNumber in 0..<documentLines.count {
            let line = documentLines[lineNumber] as NSString
            let lineRange = NSRange(location: 0, length: line.length)
            let lineString = line as String

            if (previousLineHadContent && (dashRegex?.numberOfMatches(in: lineString, options: [], range: lineRange) ?? 0) != 0) ||
                (imgRegex?.numberOfMatches(in: lineString, options: [], range: lineRange) ?? 0) != 0 ||
                (headerRegex?.numberOfMatches(in: lineString, options: [], range: lineRange) ?? 0) != 0 {
                // Calculate where this header/image appears vertically in the editor
                let glyphRange = layoutManager.glyphRange(
                    forCharacterRange: NSRange(location: characterCount, length: line.length),
                    actualCharacterRange: nil)
                let topRect = layoutManager.boundingRect(forGlyphRange: glyphRange, in: editor.textContainer!)
                let headerY = NSMidY(topRect)

                if headerY <= editorContentHeight - editorVisibleHeight {
                    locations.append(NSNumber(value: Double(headerY)))
                }
            }

            previousLineHadContent = line.length != 0 &&
                (dashRegex?.numberOfMatches(in: lineString, options: [], range: lineRange) ?? 0) == 0

            characterCount += line.length + 1
        }

        editorHeaderLocations = locations
    }

    func syncScrollers() {
        let editorScrollView = editor.enclosingScrollView
        let previewScrollView = self.previewScrollView
        let editorContentHeight = CGFloat(ceilf(Float(NSHeight(editorScrollView?.documentView?.bounds ?? .zero))))
        let editorVisibleHeight = CGFloat(ceilf(Float(NSHeight(editorScrollView?.contentView.bounds ?? .zero))))
        let previewContentHeight = CGFloat(ceilf(Float(NSHeight(previewScrollView?.documentView?.bounds ?? .zero))))
        let previewVisibleHeight = CGFloat(ceilf(Float(NSHeight(previewScrollView?.contentView.bounds ?? .zero))))
        var relativeHeaderIndex = -1   // -1 is start of document, before any other header
        var currY = NSMinY(editorScrollView?.contentView.bounds ?? .zero)
        var minY: CGFloat = 0
        var maxY: CGFloat = 0

        // align the documents at the middle of the screen, except at top/bottom of document
        let topTaper = MPMAX(0, MPMIN(1.0, currY / editorVisibleHeight))
        let bottomTaper = 1.0 - MPMAX(0, MPMIN(1.0, (currY - editorContentHeight + 2 * editorVisibleHeight) / editorVisibleHeight))
        let adjustmentForScroll = topTaper * bottomTaper * editorVisibleHeight / 2

        // We start by splitting our document into lines, and then searching
        // line by line for headers or images.
        for headerYNum in editorHeaderLocations ?? [] {
            var headerY = CGFloat(headerYNum.floatValue)
            headerY -= adjustmentForScroll

            if headerY < currY {
                // The header is before our current scroll position. the closest
                // of these will be our first reference node
                relativeHeaderIndex += 1
                minY = headerY
            } else if maxY == 0 && headerY < editorContentHeight - editorVisibleHeight {
                // Skip any headers that are within the last screen of the editor.
                // we'll interpolate to the end of the document in that case.
                maxY = headerY
            }
        }

        // Usually, we'll be scrolling between two reference nodes, but toward the end
        // of the document we'll ignore nodes and reference the end of the document instead
        var interpolateToEndOfDocument = false

        if maxY == 0 {
            // We only have a reference node before our current position,
            // but not after, so we'll use the end of the document.
            maxY = editorContentHeight - editorVisibleHeight + adjustmentForScroll
            interpolateToEndOfDocument = true
        }

        // We are currently at currY offset, between minY and maxY, which represent
        // headers indexed by relativeHeaderIndex and relativeHeaderIndex+1.
        currY = MPMAX(0, currY - minY)
        maxY -= minY
        minY -= minY
        let percentScrolledBetweenHeaders = MPMAX(0, MPMIN(1.0, currY / maxY))

        // Now that we know where the editor position is relative to two reference nodes,
        // we need to find the positions of those nodes in the HTML preview
        var topHeaderY: CGFloat = 0
        var bottomHeaderY = previewContentHeight - previewVisibleHeight

        // Find the Y positions in the preview window that we're scrolling between.
        // The Objective-C compared the NSUInteger count with an NSInteger index, i.e. as
        // unsigned: with index -1 the first test is false (hence the bit patterns below).
        let webViewHeaderLocations = self.webViewHeaderLocations ?? []
        let count = UInt(webViewHeaderLocations.count)
        if count > UInt(bitPattern: relativeHeaderIndex) {
            topHeaderY = CGFloat(floorf(Float(webViewHeaderLocations[relativeHeaderIndex].doubleValue))) - adjustmentForScroll
        }

        if !interpolateToEndOfDocument && count > UInt(bitPattern: relativeHeaderIndex + 1) {
            bottomHeaderY = CGFloat(ceilf(Float(webViewHeaderLocations[relativeHeaderIndex + 1].doubleValue))) - adjustmentForScroll
        }

        // Now we scroll percentScrolledBetweenHeaders percent between those two positions in the webview
        let previewY = topHeaderY + (bottomHeaderY - topHeaderY) * percentScrolledBetweenHeaders
        if var contentBounds = previewScrollView?.contentView.bounds {
            contentBounds.origin.y = previewY
            previewScrollView?.contentView.bounds = contentBounds
        }
    }
}
