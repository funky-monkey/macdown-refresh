//
//  NSString+Lookup.swift
//  MacDown
//
//  Swift port of NSString+Lookup.{h,m}. Exposed to Objective-C unchanged.
//

import Foundation

extension NSString {
    @objc(locationOfFirstNewlineBefore:)
    func locationOfFirstNewline(before location: UInt) -> Int {
        let location = min(location, UInt(length))
        var start = 0
        getLineStart(&start, end: nil, contentsEnd: nil, for: NSRange(location: Int(location), length: 0))
        return start - 1
    }

    @objc(locationOfFirstNewlineAfter:)
    func locationOfFirstNewline(after location: UInt) -> UInt {
        let location = min(location &+ 1, UInt(length))
        var end = 0
        getLineStart(nil, end: nil, contentsEnd: &end, for: NSRange(location: Int(location), length: 0))
        return UInt(end)
    }

    @objc(locationOfFirstNonWhitespaceCharacterInLineBefore:)
    func locationOfFirstNonWhitespaceCharacterInLine(before loc: UInt) -> UInt {
        var p = locationOfFirstNewline(before: loc) + 1
        let loc = min(loc, UInt(length))
        // `p < loc` compared unsigned in Objective-C (p is never negative here).
        while UInt(bitPattern: p) < loc && MPCharacterIsWhitespace(character(at: p)) {
            p += 1
        }
        return UInt(bitPattern: p)
    }

    @objc(matchesForPattern:)
    func matches(forPattern p: String) -> [NSTextCheckingResult]? {
        guard let e = try? NSRegularExpression(pattern: p, options: []) else { return nil }
        return e.matches(in: self as String, options: [], range: NSRange(location: 0, length: length))
    }

    @objc(frontMatter:)
    func frontMatter(_ contentOffset: UnsafeMutablePointer<UInt>?) -> Any? {
        let pattern = "^-{3}[\r\n]+(.*?[\r\n]+)((?:-{3})|(?:\\.{3}))"
        let regex = try? NSRegularExpression(pattern: pattern, options: .dotMatchesLineSeparators)
        guard let result = regex?.firstMatch(in: self as String, options: [],
                                             range: NSRange(location: 0, length: length))
        else {    // No front matter match. Do nothing.
            contentOffset?.pointee = 0
            return nil
        }

        let frontMatter = substring(with: result.range(at: 1))
        let objects = try? YAMLSerialization.objects(withYAMLString: frontMatter,
                                                     options: kYAMLReadOptionStringScalars)
        guard let objects = objects as? [Any], !objects.isEmpty else {
            contentOffset?.pointee = 0
            return nil
        }
        contentOffset?.pointee = UInt(result.range(at: 0).length)
        return objects[0]
    }

    @objc(titleString)
    func titleString() -> String? {
        var pattern = "\\s+(\\S.*)$"

        // Try to find the highest ranked title.
        for _ in 0..<6 {
            pattern = "#" + pattern
            let regex = try? NSRegularExpression(pattern: "^" + pattern, options: .anchorsMatchLines)
            if let result = regex?.firstMatch(in: self as String, options: [],
                                              range: NSRange(location: 0, length: length)) {
                return substring(with: result.range(at: 1))
            }
        }
        return nil
    }

    @objc(hasExtension:)
    func hasExtension(_ ext: String) -> Bool {
        return pathExtension == ext
    }
}
