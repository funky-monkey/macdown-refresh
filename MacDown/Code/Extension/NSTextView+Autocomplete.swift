//
//  NSTextView+Autocomplete.swift
//  MacDown
//
//  Swift port of NSTextView+Autocomplete.{h,m}. Exposed to Objective-C unchanged.
//
//  Everything works on NSString (UTF-16 offsets, Objective-C comparison semantics) and on
//  wrapping integer arithmetic where the Objective-C code relied on NSUInteger underflow.
//

import AppKit

private let kLeftSingleQuotation: unichar = 0x2018
private let kRightSingleQuotation: unichar = 0x2019
private let kLeftDoubleQuotation: unichar = 0x201c
private let kRightDoubleQuotation: unichar = 0x201d
private let kLeftAngleSingleQuotation: unichar = 0x2039
private let kRightAngleSingleQuotation: unichar = 0x203a
private let kLeftAngleDoubleQuotation: unichar = 0x00ab
private let kRightAngleDoubleQuotation: unichar = 0x00bb
private let kLeftAngleSingleBracket: unichar = 0x3008
private let kRightAngleSingleBracket: unichar = 0x3009
private let kLeftAngleDoubleBracket: unichar = 0x300a
private let kRightAngleDoubleBracket: unichar = 0x300b

private let kMatchingCharactersMap: [(unichar, unichar)] = [
    (0x28, 0x29),       // ( )
    (0x5b, 0x5d),       // [ ]
    (0x7b, 0x7d),       // { }
    (0x3c, 0x3e),       // < >
    (0x27, 0x27),       // ' '
    (0x22, 0x22),       // " "
    (0xff08, 0xff09),   // full-width parentheses
    (0x300c, 0x300d),   // corner brackets
    (0x300e, 0x300f),   // white corner brackets
    (kLeftSingleQuotation, kRightSingleQuotation),
    (kLeftDoubleQuotation, kRightDoubleQuotation),
    (kLeftAngleSingleQuotation, kRightAngleSingleQuotation),    // Latin Single Guillemet
    (kLeftAngleDoubleQuotation, kRightAngleDoubleQuotation),    // Latin Double Guillemet
    (kLeftAngleSingleBracket, kRightAngleSingleBracket),        // East Asian Single Guillemet
    (kLeftAngleDoubleBracket, kRightAngleDoubleBracket),        // East Asian Double Guillemet
]

private let kStrikethroughCharacter: unichar = 0x7e    // ~

private let kMarkupCharacters: [unichar] = [0x2a, 0x5f, 0x60, 0x3d]    // * _ ` =

private let kListLineHeadPattern =
    "^(\\s*)((?:(?:\\*|\\+|-|)\\s+)?)((?:\\d+\\.\\s+)?)((?:\\[[ xX]\\]\\s+)?)(\\S)?"
private let kBlockquoteLinePattern = "^((?:\\> ?)+).*$"

// Read-only after initialisation, so safe to share across isolation domains.
nonisolated(unsafe) private let boundaryCharacters: NSCharacterSet = {
    let s = NSMutableCharacterSet.whitespaceAndNewline()
    s.formUnion(with: CharacterSet.punctuationCharacters)
    return s.copy() as! NSCharacterSet
}()

// Loaded once, on first use (like the dispatch_once in the Objective-C code).
nonisolated(unsafe) private let mappedContentMap: NSDictionary? = MPGetDataMap("data") as NSDictionary?

private extension String {
    var ns: NSString { self as NSString }
}

/// Concatenates through NSString, so that text cut in the middle of a surrogate pair by a
/// selection survives (a native Swift String would replace the lone surrogates).
private func concatenated(_ parts: String...) -> NSString {
    let result = NSMutableString()
    for part in parts {
        result.append(part)
    }
    return result
}

extension NSTextView {

    @objc(substringInRange:isSurroundedByPrefix:suffix:)
    func substring(in range: NSRange, isSurroundedByPrefix prefix: String, suffix: String) -> Bool {
        let content = string.ns
        let location = range.location
        let length = range.length
        if content.length < location + length + suffix.ns.length {
            return false
        }
        if location < prefix.ns.length {
            return false
        }

        if !content.substring(from: location + length).ns.hasPrefix(suffix)
            || !content.substring(to: location).ns.hasSuffix(prefix) {
            return false
        }

        // Emphasis (*) requires special treatment because we need to eliminate
        // strong (**) but not strong-emphasis (***).
        if !prefix.ns.isEqual(to: "*") || !suffix.ns.isEqual(to: "*") {
            return true
        }
        if substring(in: range, isSurroundedByPrefix: "***", suffix: "***") {
            return true
        }
        if substring(in: range, isSurroundedByPrefix: "**", suffix: "**") {
            return false
        }
        return true
    }

    @objc(insertSpacesForTab)
    func insertSpacesForTab() {
        var spaces = "    ".ns
        let currentLocation = selectedRange.location
        let p = string.ns.locationOfFirstNewline(before: UInt(currentLocation))

        // Calculate how deep we need to go.
        let offset = (currentLocation - p - 1) % 4
        if offset != 0 {
            spaces = spaces.substring(from: offset).ns
        }
        insertText(spaces as String, replacementRange: selectedRange)
    }

    @objc(completeMatchingCharactersForTextInRange:withString:strikethroughEnabled:)
    func completeMatchingCharactersForText(in range: NSRange, with str: String, strikethroughEnabled strikethrough: Bool) -> Bool {
        let stringLength = str.ns.length

        // Character insert without selection.
        if range.length == 0 && stringLength == 1 {
            let location = range.location
            if completeMatchingCharacter(forText: str, atLocation: UInt(location)) {
                return true
            }
        }
        // Character insert with selection (i.e. select and replace).
        else if range.length > 0 && stringLength == 1 {
            let character = str.ns.character(at: 0)
            if wrapMatchingCharacters(ofCharacter: character, aroundTextIn: range, strikethroughEnabled: strikethrough) {
                return true
            }
        }
        return false
    }

    @objc(completeMatchingCharacterForText:atLocation:)
    func completeMatchingCharacter(forText text: String, atLocation location: UInt) -> Bool {
        let location = Int(location)
        let content = string.ns
        let contentLength = content.length

        let hasMarkedText = self.hasMarkedText()
        let c = text.ns.character(at: 0)
        var n: unichar = 0x20
        var p: unichar = 0x20
        if location < contentLength {
            n = content.character(at: location)
        }
        if location > 0 && location <= contentLength {
            p = content.character(at: location - 1)
        }

        for (open, close) in kMatchingCharactersMap {
            // Ignore IM input of ASCII charaters.
            if hasMarkedText && open < 0x100 {
                continue
            }

            // First part of matching characters.
            if boundaryCharacters.characterIsMember(n) && c == open
                && (boundaryCharacters.characterIsMember(p) || open != close) {
                var range = NSRange(location: location, length: 0)
                var completion = String(utf16CodeUnits: [open, close], count: 2)
                // Mimic OS X's quote substitution if it's on.
                if isAutomaticQuoteSubstitutionEnabled {
                    var quote: unichar = 0
                    switch open {
                    case 0x22:
                        quote = kLeftDoubleQuotation
                    case 0x27:
                        quote = kLeftSingleQuotation
                    default:
                        break
                    }
                    if quote != 0 {
                        completion = String(utf16CodeUnits: [quote], count: 1)
                    }
                }
                insertText(completion, replacementRange: range)

                range.location += text.ns.length
                selectedRange = range
                return true
            }
            // Second part of matching characters (shift without really inserting).
            else if c == close && n == close {
                selectedRange = NSRange(location: location + 1, length: 0)
                return true
            }
        }
        return false
    }

    @objc(wrapTextInRange:withPrefix:suffix:)
    func wrapText(in range: NSRange, withPrefix prefix: unichar, suffix: unichar) {
        var range = range
        let text = string.ns.substring(with: range)
        let p = String(utf16CodeUnits: [prefix], count: 1)
        let s = String(utf16CodeUnits: [suffix], count: 1)
        let wrapped = concatenated(p, text, s)
        insertText(wrapped, replacementRange: range)

        range.location += 1
        selectedRange = range
    }

    @objc(wrapMatchingCharactersOfCharacter:aroundTextInRange:strikethroughEnabled:)
    func wrapMatchingCharacters(ofCharacter character: unichar, aroundTextIn range: NSRange, strikethroughEnabled isStrikethroughEnabled: Bool) -> Bool {
        for (open, close) in kMatchingCharactersMap {
            if character == open {
                wrapText(in: range, withPrefix: open, suffix: close)
                return true
            }
        }
        for markup in kMarkupCharacters {
            if character == markup {
                wrapText(in: range, withPrefix: character, suffix: character)
                return true
            }
        }
        if isStrikethroughEnabled && character == kStrikethroughCharacter {
            wrapText(in: range, withPrefix: character, suffix: character)
            return true
        }
        return false
    }

    @objc(deleteMatchingCharactersAround:)
    func deleteMatchingCharacters(around location: UInt) -> Bool {
        let location = Int(location)
        let content = string.ns
        if location == 0 || location >= content.length {
            return false
        }

        let f = content.character(at: location - 1)
        let b = content.character(at: location)

        for (open, close) in kMatchingCharactersMap {
            if f == open && b == close {
                let range = NSRange(location: location - 1, length: 2)
                shouldChangeText(in: range, replacementString: "")
                replaceCharacters(in: range, with: "")
                return true
            }
        }
        return false
    }

    @objc(unindentForSpacesBefore:)
    func unindentForSpaces(before location: UInt) -> Bool {
        let location = Int(location)
        let content = string.ns

        var whitespaceCount = 0
        while location - whitespaceCount > 0
                && content.character(at: location - whitespaceCount - 1) == 0x20 {
            whitespaceCount += 1
            if whitespaceCount >= 4 {
                break
            }
        }
        if whitespaceCount < 2 {
            return false
        }

        let lineStart = content.locationOfFirstNewline(before: UInt(location)) + 1
        if location <= lineStart {
            return false
        }

        var offset = (location - lineStart) % 4
        if offset == 0 {
            offset = 4
        }
        if whitespaceCount < offset {
            offset = whitespaceCount
        }

        let range = NSRange(location: location - offset, length: offset)
        shouldChangeText(in: range, replacementString: "")
        replaceCharacters(in: range, with: "")
        return true
    }

    @objc(toggleForMarkupPrefix:suffix:)
    func toggleForMarkupPrefix(_ prefix: String, suffix: String) -> Bool {
        var range = selectedRange
        let selection = string.ns.substring(with: range)
        var isOn = false

        // Selection is already marked-up. Clear markup and maintain selection.
        let poff = prefix.ns.length
        if substring(in: range, isSurroundedByPrefix: prefix, suffix: suffix) {
            let sub = NSRange(location: range.location - poff,
                              length: selection.ns.length + poff + suffix.ns.length)
            insertText(selection, replacementRange: sub)
            range.location = sub.location
            isOn = false
        }
        // Selection is normal. Mark it up and maintain selection.
        else {
            let text = concatenated(prefix, selection, suffix)
            insertText(text, replacementRange: range)
            range.location += poff
            isOn = true
        }
        selectedRange = range
        return isOn
    }

    @objc(toggleBlockWithPattern:prefix:)
    func toggleBlock(withPattern pattern: String, prefix: String) {
        let regex = try? NSRegularExpression(pattern: pattern, options: [])
        let content = string.ns
        var selectedRange = self.selectedRange
        let lineRange = content.lineRange(for: selectedRange)

        var toProcess = content.substring(with: lineRange).ns
        var hasTrailingNewline = false
        if toProcess.hasSuffix("\n") {
            toProcess = toProcess.substring(to: toProcess.length - 1).ns
            hasTrailingNewline = true
        }

        let lines = toProcess.components(separatedBy: "\n")

        var isMarked = true
        for line in lines {
            // A pattern that fails to compile leaves the regex nil, which matched at {0, 0}.
            let matchRange = regex?.rangeOfFirstMatch(in: line, options: [],
                                                      range: NSRange(location: 0, length: line.ns.length))
                ?? NSRange(location: 0, length: 0)
            if matchRange.location == NSNotFound {
                isMarked = false
                break
            }
        }

        let prefixLength = prefix.ns.length
        var modLines: [String] = []
        modLines.reserveCapacity(lines.count)

        var totalShift = 0
        for original in lines {
            var line = original
            if line.ns.length != 0 {
                totalShift += prefixLength
            }
            if !isMarked {
                line = prefix + line
            } else {
                line = line.ns.substring(from: prefixLength)
            }
            modLines.append(line)
        }

        var processed = modLines.joined(separator: "\n")
        if hasTrailingNewline {
            processed = "\(processed)\n"
        }
        insertText(processed, replacementRange: lineRange)

        // The selection arithmetic below is NSUInteger arithmetic in the original: use wrapping
        // operators and unsigned comparisons so underflow behaves the same.
        if !isMarked {
            selectedRange.location += prefixLength
            if selectedRange.length + totalShift >= prefixLength {
                selectedRange.length = selectedRange.length &+ (totalShift &- prefixLength)
            } else {    // Underflow.
                selectedRange.length = 0
            }
        } else {
            if prefixLength <= selectedRange.location {
                selectedRange.location -= prefixLength
            } else {    // Underflow.
                selectedRange.location = 0
            }
            if UInt(bitPattern: totalShift &- prefixLength) <= UInt(bitPattern: selectedRange.length) {
                selectedRange.length = selectedRange.length &- (totalShift &- prefixLength)
            } else {    // Underflow.
                selectedRange.length = 0
            }

            if UInt(bitPattern: selectedRange.location) < UInt(bitPattern: lineRange.location) {
                selectedRange.length = selectedRange.length &- (lineRange.location &- selectedRange.location)
                selectedRange.location = lineRange.location
            }
        }
        self.selectedRange = selectedRange
    }

    @objc(indentSelectedLinesWithPadding:)
    func indentSelectedLines(withPadding padding: String) {
        let content = string.ns
        var selectedRange = self.selectedRange
        let lineRange = content.lineRange(for: selectedRange)

        let toProcess = content.substring(with: lineRange).ns
        let lines = toProcess.components(separatedBy: "\n")
        var modLines: [String] = []
        modLines.reserveCapacity(lines.count)
        let paddingLength = padding.ns.length

        var totalShift = 0
        for line in lines {
            if line.ns.length != 0 {
                totalShift += paddingLength
            }
            modLines.append(padding + line)
        }
        if let last = modLines.last, last.ns.isEqual(to: padding) {
            modLines.removeLast()
            modLines.append("")
        }
        let processed = modLines.joined(separator: "\n")
        insertText(processed, replacementRange: lineRange)

        selectedRange.location += paddingLength
        selectedRange.length += (totalShift > paddingLength) ? totalShift - paddingLength : 0
        self.selectedRange = selectedRange
    }

    @objc(unindentSelectedLines)
    func unindentSelectedLines() {
        let content = string.ns
        var selectedRange = self.selectedRange
        let lineRange = content.lineRange(for: selectedRange)

        // Get the lines to unindent.
        let toProcess = content.substring(with: lineRange).ns
        let lines = toProcess.components(separatedBy: "\n")

        // This will hold the modified lines.
        var modLines: [String] = []
        modLines.reserveCapacity(lines.count)

        // Unindent the lines one by one, and put them in the new array.
        var firstShift = 0      // Indentation of the first line.
        var totalShift = 0      // Indents removed in total.
        for (index, original) in lines.enumerated() {
            var line = original
            let lineLength = line.ns.length
            var shift = 0

            while shift < 4 {
                if shift >= lineLength {
                    break
                }
                let c = line.ns.character(at: shift)
                if c == 0x09 {  // tab
                    shift += 1
                }
                if c != 0x20 {
                    break
                }
                shift += 1
            }
            if index == 0 {
                firstShift += shift
            }
            totalShift += shift
            if shift != 0 && shift < lineLength {
                line = line.ns.substring(from: shift)
            }
            modLines.append(line)
        }

        // Join the processed lines, and replace the original with them.
        let processed = modLines.joined(separator: "\n")
        insertText(processed, replacementRange: lineRange)

        // Modify the selection range so that the same text (minus removed spaces)
        // are selected.
        selectedRange.location = selectedRange.location &- firstShift
        selectedRange.length = selectedRange.length &- (totalShift &- firstShift)
        self.selectedRange = selectedRange
    }

    @objc(insertMappedContent)
    func insertMappedContent() -> Bool {
        let content = string.ns
        let contentLength = content.length
        if contentLength > 20 {
            return false
        }

        guard let mapped = mappedContentMap?[content] as? NSData else {
            return false
        }
        let components = [NSTemporaryDirectory(), String(format: "%lu", content.hash)]
        let path = NSString.path(withComponents: components)
        mapped.write(toFile: path, atomically: false)
        let text = "![\(content)](\(path))"
        insertText(text, replacementRange: NSRange(location: 0, length: contentLength))
        selectedRange = NSRange(location: 2, length: contentLength)
        return true
    }

    @objc(completeNextListItem:)
    func completeNextListItem(_ autoIncrement: Bool) -> Bool {
        let selectedRange = self.selectedRange
        var location = selectedRange.location
        let content = string.ns
        if selectedRange.length != 0 || content.length == 0 {
            return false
        }

        let start = content.locationOfFirstNewline(before: UInt(location)) + 1
        let end = location
        let nonwhitespace = Int(content.locationOfFirstNonWhitespaceCharacterInLine(before: UInt(location)))

        // No non-whitespace character at this line.
        if nonwhitespace == location {
            return false
        }

        let range = NSRange(location: start, length: end - start)
        let line = string.ns.substring(with: range).ns

        let regex = try! NSRegularExpression(pattern: kListLineHeadPattern,
                                             options: .anchorsMatchLines)
        guard let result = regex.firstMatch(in: line as String, options: [],
                                            range: NSRange(location: 0, length: line.length)),
              result.range.location != NSNotFound else {
            return false
        }

        var t: String? = nil
        let isUl = result.range(at: 2).length != 0
        let isOl = result.range(at: 3).length != 0
        let hasCheckbox = result.range(at: 4).length != 0
        let previousLineEmpty = result.range(at: 5).length == 0
        if previousLineEmpty {
            var replaceRange = NSRange(location: NSNotFound, length: 0)
            if isUl {
                replaceRange = result.range(at: 2)
            } else if isOl {
                replaceRange = result.range(at: 3)
            }
            if replaceRange.length != 0 {
                replaceRange.location += start
                shouldChangeText(in: range, replacementString: "")
                replaceCharacters(in: range, with: "")
            }
            t = ""
        } else if isUl {
            var range = result.range(at: 2)
            range.length -= 1       // Exclude trailing whitespace.
            var s = line.substring(with: range)
            if hasCheckbox {
                s += " [ ]"
            }
            t = s
        } else if isOl {
            var range = result.range(at: 3)
            range.length -= 1       // Exclude trailing space.
            let captured = line.substring(with: range)
            var i = captured.ns.integerValue
            if autoIncrement {
                i += 1
            }
            var s = String(format: "%ld.", i)
            if hasCheckbox {
                s += " [ ]"
            }
            t = s
        }
        guard let t else {
            return false
        }

        insertNewline(self)
        location += 1   // Shift for inserted newline.

        let indent = line.substring(with: result.range(at: 1))
        let contentLength = content.length

        // Has matching list item. Only insert indent.
        var r = NSRange(location: location, length: t.ns.length)
        if contentLength > location + t.ns.length
            && content.substring(with: r).ns.isEqual(to: t) {
            insertText(indent, replacementRange: self.selectedRange)
            return true
        }

        var it = "\(indent)\(t)"

        // Has indent and matching list item. Accept it.
        r = NSRange(location: location, length: it.ns.length)
        if contentLength > location + it.ns.length
            && content.substring(with: r).ns.isEqual(to: it) {
            return true
        }

        // Insert completion for normal cases.
        if t.ns.length != 0 {
            it = "\(it) "
        }
        insertText(it, replacementRange: self.selectedRange)
        return true
    }

    @objc(completeNextBlockquoteLine)
    func completeNextBlockquoteLine() -> Bool {
        let selectedRange = self.selectedRange
        let content = string.ns
        let contentLength = content.length
        if selectedRange.length != 0 || contentLength == 0 {
            return false
        }

        let lineRange = content.lineRange(for: selectedRange)
        let line = content.substring(with: lineRange).ns

        let regex = try! NSRegularExpression(pattern: kBlockquoteLinePattern,
                                             options: .anchorsMatchLines)
        guard let result = regex.firstMatch(in: line as String, options: [],
                                            range: NSRange(location: 0, length: lineRange.length)),
              result.range.location != NSNotFound else {
            return false
        }

        insertNewline(self)

        let markersRange = result.range(at: 1)
        let markers = line.substring(with: markersRange)
        let nextLineStart = selectedRange.location + 1

        // Has identical markers. Accept this.
        let nextMarkersRange = NSRange(location: nextLineStart, length: markersRange.length)
        if contentLength > nextLineStart + markersRange.length {
            let nextMarkers = content.substring(with: nextMarkersRange)
            if nextMarkers.ns.isEqual(to: markers) {
                return true
            }
        }

        // Insert completion.
        insertText(markers, replacementRange: self.selectedRange)
        return true
    }

    @objc(completeNextIndentedLine)
    func completeNextIndentedLine() -> Bool {
        let selectedRange = self.selectedRange
        if selectedRange.length != 0 {
            return false
        }

        let content = string.ns
        let start = content.lineRange(for: selectedRange).location
        let end = Int(content.locationOfFirstNonWhitespaceCharacterInLine(before: UInt(selectedRange.location)))
        if end <= start {
            return false
        }

        insertNewline(self)
        let indentRange = NSRange(location: start, length: end - start)
        insertText(content.substring(with: indentRange), replacementRange: self.selectedRange)
        return true
    }

    @objc(makeHeaderForSelectedLinesWithLevel:)
    func makeHeaderForSelectedLines(withLevel level: UInt) {
        assert(level <= 6, "Should be 1-6, or 0 (convert to paragraph).")
        let content = string.ns
        var selectedRange = self.selectedRange
        let lineRange = content.lineRange(for: selectedRange)

        var header = "###### ".ns.substring(from: Int(6 &- level)).ns
        if level == 0 {
            header = header.substring(to: header.length - 1).ns
        }
        let headerString = header as String
        let headerLength = header.length
        let regex = try! NSRegularExpression(pattern: "^(#+ )*.*?$",
                                             options: .dotMatchesLineSeparators)

        var processedLines: [String] = []
        let toProcess = content.substring(with: lineRange).ns
        let lines = toProcess.components(separatedBy: "\n")
        let lineCount = lines.count
        var firstShift = 0
        var totalShift = 0
        for (index, line) in lines.enumerated() {
            let result = regex.firstMatch(in: line, options: [],
                                          range: NSRange(location: 0, length: line.ns.length))
            let rangeCount = result?.numberOfRanges ?? 0

            // Don't process empty/whitespace-only lines unless it's the only line.
            if lineCount > 1 {
                let sentinel = Int(line.ns.locationOfFirstNonWhitespaceCharacterInLine(before: UInt(line.ns.length)))
                if sentinel == line.ns.length {
                    processedLines.append(line)
                    continue
                }
            }

            var lineContent = line
            var headerRange = NSRange(location: 0, length: 0)
            if rangeCount > 1 {
                headerRange = result!.range(at: 1)
            }
            if headerRange.location != NSNotFound {
                let start = headerRange.location + headerRange.length
                lineContent = line.ns.substring(from: start)
            }
            processedLines.append(headerString + lineContent)

            let shift = headerLength - headerRange.length
            if index == 0 {
                firstShift += shift
            }
            totalShift += shift
        }
        let processed = processedLines.joined(separator: "\n")
        insertText(processed, replacementRange: lineRange)

        selectedRange.location = selectedRange.location &+ firstShift
        selectedRange.length = selectedRange.length &+ (totalShift &- firstShift)
        self.selectedRange = selectedRange
    }
}
