//
//  MPEditorView.swift
//  MacDown
//
//  Swift port of MPEditorView.{h,m}. Exposed to Objective-C unchanged; instantiated from
//  MPDocument.xib by class name.
//
//  The Objective-C original guarded scrollsPastEnd and contentRect with @synchronized(self).
//  The class is main-actor isolated here, so the lock is no longer needed.
//

import AppKit

private func areRectsEqual(_ r1: NSRect, _ r2: NSRect) -> Bool {
    return (r1.origin.x == r2.origin.x && r1.origin.y == r2.origin.y
            && r1.size.width == r2.size.width
            && r1.size.height == r2.size.height)
}

private let visibleCharacterSet = CharacterSet.whitespacesAndNewlines.inverted

@objc(MPEditorView)
@MainActor
class MPEditorView: NSTextView, NSTextViewDelegate {

    // MARK: - Accessors

    private var _scrollsPastEnd = false

    @objc var scrollsPastEnd: Bool {
        get {
            return _scrollsPastEnd
        }
        set {
            _scrollsPastEnd = newValue
            if newValue {
                OperationQueue.main.addOperation { [self] in
                    MainActor.assumeIsolated { updateContentGeometry() }
                }
            } else {
                // Clears contentRect to fallback to self.frame.
                _contentRect = NSRect.zero
            }
        }
    }

    /// Distraction-free writing: the text sits on a sheet of paper in the middle of the window.
    static let paperWidth: CGFloat = 780
    static let paperMargin: CGFloat = 70
    /// A4 proportions, so the page-break lines fall where a printed page would end.
    static let paperPageHeight: CGFloat = 780 * 297 / 210

    @objc var paperMode = false {
        didSet { if paperMode != oldValue { needsDisplay = true } }
    }

    @objc var showsPageBreaks = true {
        didSet { if showsPageBreaks != oldValue { needsDisplay = true } }
    }

    /// If set, the insertion point will be placed on that line when file is open.
    @objc var insertionPointLine: NSNumber?

    /// If set, the insertion point will be placed on that column when file is open.
    @objc var insertionPointColumn: NSNumber?

    /// The highlight color of the insertion point line.
    // FIXME: Should be linked to the theme colors schemes.
    @objc var lineHighlightColor: NSColor?

    private var _contentRect = NSRect.zero
    private var trailingHeight: CGFloat = 0

    @objc var contentRect: NSRect {
        if areRectsEqual(_contentRect, NSRect.zero) {
            return frame
        }
        return _contentRect
    }

    // NSNibAwaking is nonisolated; nib loading happens on the main thread.
    nonisolated override func awakeFromNib() {
        MainActor.assumeIsolated {
            registerForDraggedTypes([.fileURL])
            super.awakeFromNib()
            self.delegate = self
        }
    }

    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
        let sourceDragMask = sender.draggingSourceOperationMask
        let pboard = sender.draggingPasteboard

        if pboard.canReadItem(withDataConformingToTypes: ["public.jpeg"]) {
            if sourceDragMask.contains(.link) {
                return .link
            } else if sourceDragMask.contains(.copy) {
                return .copy
            }
        }

        return []
    }

    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        let pboard = sender.draggingPasteboard

        let options: [NSPasteboard.ReadingOptionKey: Any] = [
            .urlReadingFileURLsOnly: true,
            .urlReadingContentsConformToTypes: ["public.jpeg"],
        ]
        let urls = pboard.readObjects(forClasses: [NSURL.self], options: options)
        if let fileURL = urls?.first as? URL {
            /* Load data of file. */
            let fileData: Data
            do {
                fileData = try Data(contentsOf: fileURL, options: .mappedIfSafe)
            } catch {
                return false
            }
            // convert to base64 representation
            let dataString = fileData.base64EncodedString(options: [])

            // insert into text.
            let insertionPoint = selectedRanges[0].rangeValue.location
            let content = self.string as NSString
            self.string = "\(content.substring(to: insertionPoint))![](data:image/jpeg;base64,\(dataString))\(content.substring(from: insertionPoint))"
            didChangeText()
        }
        return true
    }

    override func setFrameSize(_ newSize: NSSize) {
        var newSize = newSize
        if scrollsPastEnd {
            let ch = contentRect.size.height
            let eh = enclosingScrollView?.contentSize.height ?? 0
            var offset = ch < eh ? ch : eh
            offset -= trailingHeight + 2 * textContainerInset.height
            if offset > 0 {
                newSize.height += offset
            }
        }
        super.setFrameSize(newSize)
    }

    /// Overriden to perform extra operation on initial text setup.
    ///
    /// When we first launch the editor, -didChangeText will *not* be called, so we
    /// override this to perform required resizing. The -updateContentRect is wrapped
    /// inside an NSOperation to be invoked later since the layout manager will not
    /// be invoked when the text is first set.
    ///
    /// If insertionPointLineNumber and insertionPointColumnNumber are set,
    /// we place the insertion point to this location.
    override var string: String {
        get {
            return super.string
        }
        set {
            super.string = newValue
            if scrollsPastEnd {
                OperationQueue.main.addOperation { [self] in
                    MainActor.assumeIsolated { updateContentGeometry() }
                }
            }
            placeInsertionPoint(atLine: insertionPointLine, column: insertionPointColumn)
        }
    }

    // MARK: - Utilities

    /// Places the insertion point at given line and column.
    @objc(placeInsertionPointAtLine:column:)
    func placeInsertionPoint(atLine lineNumber: NSNumber?, column columnNumber: NSNumber?) {
        var line: UInt = 1
        var column: UInt = 1
        if let lineNumber {
            line = lineNumber.uintValue
        }
        if let columnNumber {
            column = columnNumber.uintValue
        }
        let lineOffset = (self.string as NSString).lineOffset(atLineNumber: line)
        let columnOffset = column &- 1
        let offset = lineOffset &+ columnOffset
        let range = NSRange(location: Int(bitPattern: offset), length: 0)
        scrollRangeToVisible(range)
        setSelectedRange(range)
        needsDisplay = true
    }

    // MARK: - Overrides

    /// Overriden to perform extra operation on text change.
    ///
    /// Updates content height, and invoke the resizing method to apply it.
    override func didChangeText() {
        super.didChangeText()
        if scrollsPastEnd {
            updateContentGeometry()
        }
    }

    func textViewDidChangeSelection(_ notification: Notification) {
        needsDisplay = true
    }

    override func mouseDown(with event: NSEvent) {
        needsDisplay = true // Has to come before super's mouseDown.

        super.mouseDown(with: event)
    }

    override func drawBackground(in rect: NSRect) {
        super.drawBackground(in: rect)
        if paperMode { drawPaper(in: rect) }
        drawInsertionPointLineHighlight()
    }

    /// The desk around the sheet, the sheet itself, and (optionally) a dashed line where each page ends.
    private func drawPaper(in dirtyRect: NSRect) {
        let paper = backgroundColor.usingColorSpace(.sRGB) ?? backgroundColor
        // The desk is always darker than the sheet.
        let isLight = paper.brightnessComponent > 0.5
        let desk = paper.blended(withFraction: isLight ? 0.08 : 0.35, of: .black) ?? paper
        let ink = isLight ? NSColor.black : NSColor.white

        desk.setFill()
        dirtyRect.fill()

        let width = min(Self.paperWidth, bounds.width)
        let sheet = NSRect(x: ((bounds.width - width) / 2).rounded(), y: bounds.minY,
                           width: width, height: bounds.height)
        paper.setFill()
        sheet.intersection(dirtyRect).fill()
        ink.withAlphaComponent(0.14).setFill()
        NSRect(x: sheet.minX - 1, y: dirtyRect.minY, width: 1, height: dirtyRect.height).fill()
        NSRect(x: sheet.maxX, y: dirtyRect.minY, width: 1, height: dirtyRect.height).fill()

        guard showsPageBreaks else { return }
        let first = max(1, Int(dirtyRect.minY / Self.paperPageHeight))
        let last = Int(dirtyRect.maxY / Self.paperPageHeight)
        guard first <= last else { return }
        let dash = NSBezierPath()
        dash.setLineDash([6, 4], count: 2, phase: 0)
        dash.lineWidth = 1
        ink.withAlphaComponent(0.3).setStroke()
        for page in first...last {
            let y = (CGFloat(page) * Self.paperPageHeight).rounded() + 0.5
            dash.removeAllPoints()
            dash.move(to: NSPoint(x: sheet.minX, y: y))
            dash.line(to: NSPoint(x: sheet.maxX, y: y))
            dash.stroke()
        }
    }

    // MARK: - Private

    private func updateContentGeometry() {
        let content = self.string as NSString
        let manager = self.layoutManager
        let container = self.textContainer
        var r = NSRect.zero
        var junkRect = NSRect.zero
        if let manager, let container {
            r = manager.usedRect(for: container)

            let lastRange = content.rangeOfCharacter(from: visibleCharacterSet, options: .backwards)
            junkRect = r
            if lastRange.location != NSNotFound {
                let contentLength = content.length
                let firstJunkLocation = lastRange.location + lastRange.length
                let junkRange = NSRange(location: firstJunkLocation,
                                        length: contentLength - firstJunkLocation)
                junkRect = manager.boundingRect(forGlyphRange: junkRange, in: container)
            }
        }
        self.trailingHeight = junkRect.size.height

        let inset = self.textContainerInset
        r.size.width += 2 * inset.width
        r.size.height += 2 * inset.height
        self._contentRect = r

        setFrameSize(self.frame.size)   // Force size update.
    }
}
