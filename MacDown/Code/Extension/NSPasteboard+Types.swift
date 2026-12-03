//
//  NSPasteboard+Types.swift
//  MacDown
//
//  Swift port of NSPasteboard+Types.{h,m}. Exposed to Objective-C unchanged.
//

import AppKit

extension NSPasteboard {
    private static let allowedURLSchemes: Set<String> = ["http", "https", "file"]

    /// The pasteboard's string for `dataType` as a URL, if it is an http(s) or file URL.
    @objc(URLForType:)
    func url(forType dataType: NSPasteboard.PasteboardType) -> NSURL? {
        // NSURL (not URL) keeps the legacy, stricter parsing the Objective-C version had.
        guard let string = string(forType: dataType),
              let url = NSURL(string: string),
              let scheme = url.scheme else { return nil }
        return NSPasteboard.allowedURLSchemes.contains(scheme.lowercased()) ? url : nil
    }
}
