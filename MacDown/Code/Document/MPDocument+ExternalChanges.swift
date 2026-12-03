//
//  MPDocument+ExternalChanges.swift
//  MacDown
//
//  When the file of an open document is changed by another app, ask what to do instead of the
//  silent reload NSDocument does: keep the old version, update to the new one, or compare the two
//  and choose change by change.
//

import AppKit

extension MPDocument {

    /// Called when the file changes on disk. Overridden without calling super, which would reload
    /// an unedited document silently. Our own saves are filtered out in `checkForExternalChanges`.
    nonisolated override func presentedItemDidChange() {
        DispatchQueue.main.async {
            MainActor.assumeIsolated { self.scheduleExternalChangeCheck() }
        }
    }

    /// Editors often write a file in several steps, so look once things have settled.
    func scheduleExternalChangeCheck() {
        guard !externalChangeCheckScheduled else { return }
        externalChangeCheckScheduled = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            MainActor.assumeIsolated {
                self.externalChangeCheckScheduled = false
                self.checkForExternalChanges()
            }
        }
    }

    func checkForExternalChanges() {
        guard !externalChangePromptActive, editor != nil,
              let url = fileURL, url.isFileURL,
              let diskDate = (try? url.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate
        else { return }

        // Our own write, or a change already dealt with.
        if let known = fileModificationDate, abs(diskDate.timeIntervalSince(known)) < 0.001 { return }

        guard let data = try? Data(contentsOf: url), let disk = String(data: data, encoding: .utf8) else { return }
        if disk == editor.string {
            fileModificationDate = diskDate   // touched, but the text is the same
            return
        }
        promptForExternalChange(disk: disk, diskDate: diskDate, url: url)
    }

    private func promptForExternalChange(disk: String, diskDate: Date, url: URL) {
        guard let window = windowForSheet else { return }
        externalChangePromptActive = true

        let alert = NSAlert()
        alert.messageText = NSLocalizedString("File has changes from outside of this app.", comment: "External change alert.")
        var detail = String(format: NSLocalizedString("“%@” was changed by another app. Keep what you have here, update to the new version, or compare the two and choose which changes to take.", comment: "External change alert."), url.lastPathComponent)
        if isDocumentEdited {
            detail += "\n\n" + NSLocalizedString("This window also has changes that are not saved yet.", comment: "External change alert.")
        }
        alert.informativeText = detail
        alert.addButton(withTitle: NSLocalizedString("Keep old version", comment: "External change alert button."))
        alert.addButton(withTitle: NSLocalizedString("Update to new", comment: "External change alert button."))
        alert.addButton(withTitle: NSLocalizedString("Show diff", comment: "External change alert button."))

        alert.beginSheetModal(for: window) { [weak self] response in
            MainActor.assumeIsolated {
                guard let self else { return }
                switch response {
                case .alertSecondButtonReturn: self.updateToNewVersion(url: url)
                case .alertThirdButtonReturn: self.showDiff(old: self.editor.string, new: disk, diskDate: diskDate, url: url)
                default: self.keepOldVersion(diskDate: diskDate)
                }
            }
        }
    }

    // MARK: - The three answers

    /// Keep what is in the window. The file on disk now differs, so the document counts as edited, and
    /// saving later overwrites the outside change without another warning.
    private func keepOldVersion(diskDate: Date) {
        fileModificationDate = diskDate
        updateChangeCount(.changeDone)
        finishExternalChange()
    }

    private func updateToNewVersion(url: URL) {
        try? revert(toContentsOf: url, ofType: fileType ?? "net.daringfireball.markdown")
        finishExternalChange()
    }

    private func showDiff(old: String, new: String, diskDate: Date, url: URL) {
        guard let window = windowForSheet else { finishExternalChange(); return }
        let sheet = MPDiffSheet(old: old, new: new, fileName: url.lastPathComponent) { [weak self] merged in
            MainActor.assumeIsolated {
                guard let self else { return }
                self.diffSheet = nil
                switch merged {
                case .none:
                    // Cancelled: ask again, so the question is not left unanswered.
                    self.externalChangePromptActive = false
                    self.promptForExternalChange(disk: new, diskDate: diskDate, url: url)
                case .some(let text) where text == new:
                    self.updateToNewVersion(url: url)
                case .some(let text) where text == old:
                    self.keepOldVersion(diskDate: diskDate)
                case .some(let text):
                    self.markdown = text
                    self.fileModificationDate = diskDate
                    self.updateChangeCount(.changeDone)
                    self.finishExternalChange()
                }
            }
        }
        diffSheet = sheet
        sheet.present(on: window)

    }

    /// Done with one prompt; look again in case the file changed once more in the meantime.
    private func finishExternalChange() {
        externalChangePromptActive = false
        scheduleExternalChangeCheck()
    }
}
