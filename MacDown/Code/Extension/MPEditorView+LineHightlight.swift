//
//  MPEditorView+LineHightlight.swift
//  MacDown
//
//  Swift port of MPEditorView+LineHightlight.{h,m}. Exposed to Objective-C unchanged.
//  (The misspelled file name is intentional, as in the Objective-C original.)
//

import AppKit

// <http://www.cocoabuilder.com/archive/cocoa/310689-how-to-highlight-the-current-line-in-nstextview.html>
extension MPEditorView {

    // FIXME: Should be plugged into the Editor's Preferences Pane.

    /// Draws the highlight of the insertion point line. Called from
    /// `drawBackground(in:)` (-drawViewBackgroundInRect:), after the superclass has drawn the background.
    func drawInsertionPointLineHighlight() {
        let string = self.string as NSString

        guard let lineHighlightColor = self.lineHighlightColor else {
            return
        }

        let selectedRange = self.selectedRange

        if selectedRange.length > 0 {
            needsDisplay = true
            return
        }
        guard let layoutManager = self.layoutManager, let container = self.textContainer else {
            return
        }
        let containerOrigin = self.textContainerOrigin
        let containerInset = self.textContainerInset
        let viewBounds = self.bounds

        let lineWidth = viewBounds.size.width - 2 * containerInset.width
        var lineRect = NSRect.zero

        if string.substring(with: selectedRange) == "" {
            // This is the case of an empty string or the insertion point at EOL.
            let glyphRect = layoutManager.boundingRect(forGlyphRange: selectedRange, in: container)
            lineRect = NSRect(x: 0, y: glyphRect.origin.y,
                              width: lineWidth, height: glyphRect.size.height)
        } else {
            var lineRange = NSRange(location: 0, length: 0)
            layoutManager.lineFragmentUsedRect(forGlyphAt: selectedRange.location,
                                               effectiveRange: &lineRange)
            let glyphsRect = layoutManager.boundingRect(forGlyphRange: lineRange, in: container)
            lineRect = NSRect(x: 0, y: glyphsRect.origin.y,
                              width: lineWidth, height: glyphsRect.size.height)
        }

        // Convert from view coordinates to container coordinates
        let viewLineRect = lineRect.offsetBy(dx: containerOrigin.x, dy: containerOrigin.y)
        drawLineHighlight(viewLineRect, lineHighlightColor)
    }

    /// Update the color of the insertion point line highlight.
    ///
    /// Called when the theme is changed.
    ///
    /// - Fixme: Should be linked to the theme colors schemes.
    @objc func updateLineHighlightColor() {
        let selectionColor = self.selectedTextAttributes[.backgroundColor] as? NSColor
        let viewColor = self.backgroundColor
        // A missing selection color leaves the highlight color nil (messaging nil in Objective-C).
        self.lineHighlightColor = selectionColor.flatMap { viewColor.blended(withFraction: 0.25, of: $0) }
    }
}

/// Draw the insertion point line.
///
/// - Parameters:
///   - lineRect: the rect to draw in.
///   - lineHighlightColor: the color to use.
private func drawLineHighlight(_ lineRect: NSRect, _ lineHighlightColor: NSColor) {
    var lineRect = lineRect

    if NSEqualRects(lineRect, NSRect.zero) {
        return
    }

    lineRect.size.width = lineRect.size.width - 1
    lineHighlightColor.set()
    let lineWidth: CGFloat = 1.0
    let borderRect = NSInsetRect(lineRect, lineWidth / 2, lineWidth / 2)
    let borderPath = NSBezierPath(rect: borderRect)
    borderPath.lineWidth = lineWidth
    borderPath.stroke()
    borderPath.fill()
}
