//
//  MPExportPanelAccessoryViewController.swift
//  MacDown
//
//  Swift port of MPExportPanelAccessoryViewController.{h,m}.
//

import AppKit

@objc(MPExportPanelAccessoryViewController)
class MPExportPanelAccessoryViewController: NSViewController {

    // Bound to the checkboxes in the xib (key paths self.stylesIncluded and
    // self.highlightingIncluded), so they must be KVO-compliant: `dynamic`.
    @objc dynamic var stylesIncluded = false
    @objc dynamic var highlightingIncluded = false

    // The Objective-C properties declared these getter names.
    @objc func isStylesIncluded() -> Bool { return stylesIncluded }
    @objc func isHighlightingIncluded() -> Bool { return highlightingIncluded }

    @objc convenience init() {
        self.init(nibName: NSStringFromClass(type(of: self)), bundle: nil)
    }
}
