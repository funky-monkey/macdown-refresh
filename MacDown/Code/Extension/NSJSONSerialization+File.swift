//
//  NSJSONSerialization+File.swift
//  MacDown
//
//  Swift port of NSJSONSerialization+File.{h,m}. Exposed to Objective-C unchanged.
//

import Foundation

extension JSONSerialization {
    /// Reads JSON from the file at `url`.
    @objc(JSONObjectWithFileAtURL:options:error:)
    class func jsonObject(withFileAt url: URL, options: JSONSerialization.ReadingOptions = []) throws -> Any {
        guard let stream = InputStream(url: url) else {
            throw CocoaError(.fileReadUnknown, userInfo: [NSURLErrorKey: url])
        }
        stream.open()
        defer { stream.close() }
        return try jsonObject(with: stream, options: options)
    }
}
