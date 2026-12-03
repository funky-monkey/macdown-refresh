//
//  MPTextDiff.swift
//  MacDown
//
//  A line-based comparison of two versions of a text, split into unchanged runs and changes. Each
//  change can be taken from the new version or kept from the old one (used by the "Show diff" sheet
//  when a document was changed outside of the app).
//

import Foundation

@objc(MPTextDiff)
final class MPTextDiff: NSObject {

    enum Segment: Equatable {
        /// Lines that are the same in both versions.
        case common([String])
        /// A change: the lines of the old version that differ, and what replaces them in the new one.
        /// `oldStart` is the 0-based line of the old version where the change begins.
        case change(old: [String], new: [String], oldStart: Int)
    }

    private(set) var segments: [Segment] = []

    /// Number of changes (the items a user can accept or reject one by one).
    var changeCount: Int {
        segments.reduce(0) { count, segment in
            if case .change = segment { return count + 1 }
            return count
        }
    }

    init(old: String, new: String) {
        super.init()
        segments = MPTextDiff.compare(old: MPTextDiff.lines(old), new: MPTextDiff.lines(new))
    }

    /// Lines of a text. Splitting on "\n" keeps a trailing empty element for a final newline, so
    /// joining again restores the text exactly (including CRLF, whose "\r" stays on its line).
    static func lines(_ text: String) -> [String] {
        return text.components(separatedBy: "\n")
    }

    /// The text with every change taken from the new version where `acceptNew[index]` is true,
    /// and from the old version otherwise. Missing entries count as "take the new version".
    func merged(acceptNew: [Bool]) -> String {
        var result: [String] = []
        var index = 0
        for segment in segments {
            switch segment {
            case .common(let lines):
                result += lines
            case .change(let old, let new, _):
                let takeNew = index < acceptNew.count ? acceptNew[index] : true
                result += takeNew ? new : old
                index += 1
            }
        }
        return result.joined(separator: "\n")
    }

    // MARK: - Comparing

    private static func compare(old: [String], new: [String]) -> [Segment] {
        let difference = new.difference(from: old)
        var removed = Set<Int>()
        var inserted = Set<Int>()
        for change in difference {
            switch change {
            case .remove(let offset, _, _): removed.insert(offset)
            case .insert(let offset, _, _): inserted.insert(offset)
            }
        }

        var segments: [Segment] = []
        var common: [String] = []
        var i = 0
        var j = 0
        while i < old.count || j < new.count {
            let oldChanged = i < old.count && removed.contains(i)
            let newChanged = j < new.count && inserted.contains(j)
            if i < old.count && j < new.count && !oldChanged && !newChanged {
                common.append(old[i])   // unchanged on both sides: the same line
                i += 1
                j += 1
                continue
            }

            if !common.isEmpty {
                segments.append(.common(common))
                common = []
            }
            // One change: removals and insertions up to the next unchanged line (they can interleave).
            let start = i
            var oldRun: [String] = []
            var newRun: [String] = []
            while (i < old.count && (removed.contains(i) || j >= new.count))
                    || (j < new.count && (inserted.contains(j) || i >= old.count)) {
                if i < old.count && (removed.contains(i) || j >= new.count) {
                    oldRun.append(old[i])
                    i += 1
                } else if j < new.count {
                    newRun.append(new[j])
                    j += 1
                }
            }
            segments.append(.change(old: oldRun, new: newRun, oldStart: start))
        }
        if !common.isEmpty { segments.append(.common(common)) }
        return segments
    }

    // MARK: - Objective-C entry points (used by the tests)

    @objc(changeCountForOldText:newText:)
    static func changeCount(old: String, new: String) -> Int {
        return MPTextDiff(old: old, new: new).changeCount
    }

    @objc(mergeOldText:newText:acceptNew:)
    static func merge(old: String, new: String, acceptNew: [NSNumber]) -> String {
        return MPTextDiff(old: old, new: new).merged(acceptNew: acceptNew.map { $0.boolValue })
    }
}
