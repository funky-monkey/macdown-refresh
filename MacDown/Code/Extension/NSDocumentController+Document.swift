//
//  NSDocumentController+Document.swift
//  MacDown
//
//  Swift port of NSDocumentController+Document.{h,m}. Exposed to Objective-C unchanged.
//

import Cocoa

extension NSDocumentController {
    /// Explicitly note a recently used document URL for the system "Open Recent"
    /// menu. We filter out temporary files to avoid polluting the list with app
    /// internals (help/treat files, etc.).
    @objc(mp_noteNewRecentDocumentURL:)
    func mp_noteNewRecentDocumentURL(_ url: URL?) {
        guard let url, url.isFileURL else { return }

        let path = url.path
        if path.isEmpty { return }

        // Skip temp files (help, treats, other internal/generated docs).
        let tmp = NSTemporaryDirectory()
        if !tmp.isEmpty {
            var tmpResolved = ((tmp as NSString).standardizingPath as NSString).resolvingSymlinksInPath
            if !tmpResolved.isEmpty && !tmpResolved.hasSuffix("/") {
                tmpResolved += "/"
            }

            let pathResolved = ((path as NSString).standardizingPath as NSString).resolvingSymlinksInPath
            if !tmpResolved.isEmpty && pathResolved.hasPrefix(tmpResolved) {
                return
            }
        }

        // Recent-documents updates are UI-adjacent; keep it on the main queue.
        DispatchQueue.main.async {
            self.noteNewRecentDocumentURL(url)
        }
    }

    @discardableResult
    @objc(createNewEmptyDocumentForURL:display:error:)
    func createNewEmptyDocument(forURL url: URL, display: Bool) throws -> NSDocument {
        FileManager.default.createFile(atPath: url.path, contents: Data(), attributes: nil)

        let doc = try openUntitledDocumentAndDisplay(display)
        doc.isDraft = true
        doc.fileURL = url
        mp_noteNewRecentDocumentURL(url)
        return doc
    }
}
