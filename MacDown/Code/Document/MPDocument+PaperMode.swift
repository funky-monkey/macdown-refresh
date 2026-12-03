//
//  MPDocument+PaperMode.swift
//  MacDown
//
//  Distraction-free writing: in full screen the preview pane is hidden and the text sits on a sheet
//  of paper in the middle of the window, with optional page-break lines (see MPEditorView). Turned
//  on and off by entering and leaving full screen, and by the "paper in full screen" preference.
//

import AppKit

extension MPDocument {

    func registerPaperModeObservers(for window: NSWindow) {
        let center = NotificationCenter.default
        center.addObserver(self, selector: #selector(windowDidEnterFullScreen(_:)),
                           name: NSWindow.didEnterFullScreenNotification, object: window)
        center.addObserver(self, selector: #selector(windowWillExitFullScreen(_:)),
                           name: NSWindow.willExitFullScreenNotification, object: window)
    }

    @objc func windowDidEnterFullScreen(_ notification: Notification) {
        updatePaperMode()
    }

    @objc func windowWillExitFullScreen(_ notification: Notification) {
        setPaperMode(false)
    }

    /// Re-evaluates paper mode from the preference and the current full-screen state.
    func updatePaperMode() {
        let isFullScreen = windowForSheet?.styleMask.contains(.fullScreen) ?? false
        setPaperMode(isFullScreen && preferences.editorPaperInFullScreen)
    }

    private func setPaperMode(_ on: Bool) {
        guard editor != nil, on != paperModeActive else { return }
        paperModeActive = on
        editor.paperMode = on
        if on {
            if previewVisible {
                toggleSplitterCollapsingEditorPane(false)
                paperModeHidPreview = true
            }
        } else if paperModeHidPreview {
            paperModeHidPreview = false
            if !previewVisible { toggleSplitterCollapsingEditorPane(false) }
        }
        adjustEditorInsets()
        editor.needsDisplay = true
    }
}
