//
//  MPPreferencesViewController.swift
//  MacDown
//
//  Swift port of MPPreferencesViewController.{h,m}. The notification names that
//  were declared here live in MPPreferencesConstants.h.
//

import AppKit

// Wide enough that all preference tabs fit in the toolbar instead of
// collapsing into the "»" overflow menu.
private let MPPreferencesMinimumWidth: CGFloat = 560.0

@objc(MPPreferencesViewController)
class MPPreferencesViewController: NSViewController {

    override func loadView() {
        super.loadView()
        var frame = view.frame
        // Fixed xib sizes predate larger modern controls: never clip a pane, grow
        // it to the height its Auto Layout content needs.
        frame.size.height = max(frame.size.height, view.fittingSize.height)
        frame.size.width = max(frame.size.width, MPPreferencesMinimumWidth)
        view.frame = frame
    }

    @objc convenience init() {
        self.init(nibName: NSStringFromClass(type(of: self)), bundle: nil)
    }

    @objc var preferences: MPPreferences {
        return MPPreferences.sharedInstance()
    }
}
