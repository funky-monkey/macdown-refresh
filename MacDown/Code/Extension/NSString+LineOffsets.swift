//
//  NSString+LineOffsets.swift
//  MacDown
//
//  Swift port of NSString+LineOffsets.{h,m}. Exposed to Objective-C unchanged.
//

import Foundation

extension NSString {
    /// Offset of the start of every line, beginning with 0; the last entry is the offset past the final line.
    @objc var lineOffsets: [NSNumber] {
        var offset = 0
        var offsets: [NSNumber] = [NSNumber(value: offset)]
        enumerateLines { line, _ in
            offset += line.utf16.count + 1
            offsets.append(NSNumber(value: offset))
        }
        return offsets
    }

    /// Offset of the start of the given (1-based) line.
    @objc(getOffsetOfLineAtLineNumber:)
    func lineOffset(atLineNumber lineNumber: UInt) -> UInt {
        // `&-` keeps the Objective-C behaviour for line 0: the index wraps around and the offset
        // ends up past every line, instead of trapping.
        let lineIndex = lineNumber &- 1
        var currentIndex: UInt = 0
        var offset: UInt = 0
        if lineIndex > 0 {
            enumerateLines { line, stop in
                if currentIndex == lineIndex {
                    stop.pointee = true
                } else {
                    offset += UInt(line.utf16.count) + 1
                    currentIndex += 1
                }
            }
        }
        return offset
    }
}
