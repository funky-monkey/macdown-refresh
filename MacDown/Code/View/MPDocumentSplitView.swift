//
//  MPDocumentSplitView.swift
//  MacDown
//
//  Swift port of MPDocumentSplitView.{h,m}. Exposed to Objective-C unchanged.
//

import AppKit

private extension NSColor {
    /// Compares two colors after converting both to the generic RGB color space.
    func isEqualToColor(_ color: NSColor?) -> Bool {
        let colorSpace = NSColorSpace.genericRGB
        let rgb1 = self.usingColorSpace(colorSpace)
        let rgb2 = color?.usingColorSpace(colorSpace)
        guard let rgb1, let rgb2 else { return false }
        return rgb1.isEqual(rgb2)
    }
}

@objc(MPDocumentSplitView)
@MainActor
class MPDocumentSplitView: NSSplitView {

    private var _dividerColor: NSColor?

    override var dividerColor: NSColor {
        if let color = _dividerColor {
            return color
        }
        return super.dividerColor
    }

    @objc(setDividerColor:)
    func setDividerColor(_ color: NSColor?) {
        if let color, color.isEqualToColor(_dividerColor) {
            return
        }
        _dividerColor = color
        needsDisplay = true
    }

    @objc var dividerLocation: CGFloat {
        get {
            let parts = subviews
            assert(parts.count == 2, "dividerLocation should only be used on two-item splits.")

            let totalWidth = frame.size.width - dividerThickness
            let leftWidth = parts[0].frame.size.width
            return leftWidth / totalWidth
        }
        set {
            var ratio = newValue
            let parts = subviews
            assert(parts.count == 2, "setDividerLocation: should only be used on two-item splits.")
            if ratio < 0.0 {
                ratio = 0.0
            } else if ratio > 1.0 {
                ratio = 1.0
            }
            let dividerThickness = self.dividerThickness
            let totalWidth = frame.size.width - dividerThickness
            let leftWidth = totalWidth * ratio
            let rightWidth = totalWidth - leftWidth
            let left = parts[0]
            let right = parts[1]

            left.frame = NSRect(x: 0.0, y: 0.0, width: leftWidth, height: left.frame.size.height)
            right.frame = NSRect(x: leftWidth + dividerThickness, y: 0.0,
                                 width: rightWidth, height: right.frame.size.height)
            setPosition(leftWidth, ofDividerAt: 0)
        }
    }

    @objc func swapViews() {
        let parts = subviews
        let left = parts[0]
        let right = parts[1]
        subviews = [right, left]
    }
}
