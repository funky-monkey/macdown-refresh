//
//  MPDiffSheet.swift
//  MacDown
//
//  A sheet that compares the text in a document window with a newer version from disk and lets the
//  user take or refuse every change on its own. The result is the merged text.
//

import AppKit

@MainActor
final class MPDiffSheet: NSObject {

    private let diff: MPTextDiff
    private let window: NSWindow
    private var checkboxes: [NSButton] = []
    private let completion: (String?) -> Void
    private weak var parent: NSWindow?
    private weak var scrollView: NSScrollView?

    /// `completion` receives the merged text, or nil when the user cancels.
    init(old: String, new: String, fileName: String, completion: @escaping (String?) -> Void) {
        diff = MPTextDiff(old: old, new: new)
        self.completion = completion
        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 780, height: 560),
                          styleMask: [.titled, .resizable], backing: .buffered, defer: false)
        super.init()
        window.title = NSLocalizedString("Changes from outside of this app", comment: "Diff sheet title.")
        window.minSize = NSSize(width: 520, height: 320)
        buildContent(fileName: fileName)
    }

    func present(on parent: NSWindow) {
        self.parent = parent
        parent.beginSheet(window) { _ in }
        window.contentView?.layoutSubtreeIfNeeded()
        scrollView?.contentView.scroll(to: .zero)
        scrollView?.reflectScrolledClipView(scrollView!.contentView)
    }

    // MARK: - Actions

    @objc private func apply(_ sender: Any?) {
        finish(diff.merged(acceptNew: checkboxes.map { $0.state == .on }))
    }

    @objc private func cancel(_ sender: Any?) {
        finish(nil)
    }

    @objc private func setAll(_ sender: NSButton) {
        let state: NSControl.StateValue = sender.tag == 1 ? .on : .off
        checkboxes.forEach { $0.state = state }
    }

    private func finish(_ result: String?) {
        parent?.endSheet(window)
        window.orderOut(nil)
        completion(result)
    }

    // MARK: - Content

    private func buildContent(fileName: String) {
        guard let content = window.contentView else { return }

        let headline = NSTextField(wrappingLabelWithString: String(
            format: NSLocalizedString("%@ was changed by another app. Red lines are what you have here, green lines are in the new version. Tick the changes you want to take.", comment: "Diff sheet explanation."),
            fileName))
        headline.translatesAutoresizingMaskIntoConstraints = false

        let stack = NSStackView()
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 10
        stack.edgeInsets = NSEdgeInsets(top: 4, left: 4, bottom: 4, right: 4)
        stack.translatesAutoresizingMaskIntoConstraints = false

        let scroll = NSScrollView()
        scroll.hasVerticalScroller = true
        scroll.drawsBackground = false
        scroll.borderType = .lineBorder
        scroll.translatesAutoresizingMaskIntoConstraints = false
        let flipped = FlippedView()
        flipped.translatesAutoresizingMaskIntoConstraints = false
        flipped.addSubview(stack)
        scroll.documentView = flipped
        scrollView = scroll
        NSLayoutConstraint.activate([
            flipped.leadingAnchor.constraint(equalTo: scroll.contentView.leadingAnchor),
            flipped.trailingAnchor.constraint(equalTo: scroll.contentView.trailingAnchor),
            flipped.topAnchor.constraint(equalTo: scroll.contentView.topAnchor),
            stack.leadingAnchor.constraint(equalTo: flipped.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: flipped.trailingAnchor),
            stack.topAnchor.constraint(equalTo: flipped.topAnchor),
            stack.bottomAnchor.constraint(equalTo: flipped.bottomAnchor),
        ])

        addHunks(to: stack)

        let takeAll = NSButton(title: NSLocalizedString("Take all new", comment: "Diff sheet."), target: self, action: #selector(setAll(_:)))
        takeAll.tag = 1
        let keepAll = NSButton(title: NSLocalizedString("Keep all old", comment: "Diff sheet."), target: self, action: #selector(setAll(_:)))
        keepAll.tag = 0
        let cancelButton = NSButton(title: NSLocalizedString("Cancel", comment: "Diff sheet."), target: self, action: #selector(cancel(_:)))
        cancelButton.keyEquivalent = "\u{1b}"
        let applyButton = NSButton(title: NSLocalizedString("Apply", comment: "Diff sheet."), target: self, action: #selector(apply(_:)))
        applyButton.keyEquivalent = "\r"

        let buttons = NSStackView(views: [takeAll, keepAll, NSView(), cancelButton, applyButton])
        buttons.orientation = .horizontal
        buttons.spacing = 8
        buttons.translatesAutoresizingMaskIntoConstraints = false

        for view in [headline, scroll, buttons] { content.addSubview(view) }
        NSLayoutConstraint.activate([
            headline.topAnchor.constraint(equalTo: content.topAnchor, constant: 16),
            headline.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 20),
            headline.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -20),
            scroll.topAnchor.constraint(equalTo: headline.bottomAnchor, constant: 12),
            scroll.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 20),
            scroll.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -20),
            buttons.topAnchor.constraint(equalTo: scroll.bottomAnchor, constant: 12),
            buttons.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 20),
            buttons.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -20),
            buttons.bottomAnchor.constraint(equalTo: content.bottomAnchor, constant: -16),
        ])
    }

    /// One box per change: a checkbox, and the lines (a little context, the old lines, the new lines).
    private func addHunks(to stack: NSStackView) {
        let segments = diff.segments
        var changeIndex = 0
        for (position, segment) in segments.enumerated() {
            guard case .change(let old, let new, let oldStart) = segment else { continue }
            var before: [String] = []
            var after: [String] = []
            if position > 0, case .common(let lines) = segments[position - 1] { before = Array(lines.suffix(2)) }
            if position + 1 < segments.count, case .common(let lines) = segments[position + 1] { after = Array(lines.prefix(2)) }

            let checkbox = NSButton(checkboxWithTitle: NSLocalizedString("Take the new version of this change", comment: "Diff sheet."), target: nil, action: nil)
            checkbox.state = .on
            checkboxes.append(checkbox)
            let lineLabel = NSTextField(labelWithString: String(format: NSLocalizedString("Line %d", comment: "Diff sheet."), oldStart + 1))
            lineLabel.textColor = .secondaryLabelColor
            let spacer = NSView()
            spacer.setContentHuggingPriority(.defaultLow, for: .horizontal)
            let header = NSStackView(views: [checkbox, spacer, lineLabel])
            header.orientation = .horizontal

            let body = NSTextField(wrappingLabelWithString: "")
            body.attributedStringValue = Self.attributedLines(before: before, old: old, new: new, after: after)
            body.isSelectable = true
            body.maximumNumberOfLines = 0
            body.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)

            let block = ChangeBlockView(views: [header, body])
            block.orientation = .vertical
            block.alignment = .leading
            block.spacing = 6
            block.edgeInsets = NSEdgeInsets(top: 8, left: 10, bottom: 8, right: 10)
            block.translatesAutoresizingMaskIntoConstraints = false

            stack.addArrangedSubview(block)
            block.leadingAnchor.constraint(equalTo: stack.leadingAnchor, constant: 4).isActive = true
            block.trailingAnchor.constraint(equalTo: stack.trailingAnchor, constant: -4).isActive = true
            header.widthAnchor.constraint(equalTo: block.widthAnchor, constant: -20).isActive = true
            body.widthAnchor.constraint(equalTo: block.widthAnchor, constant: -20).isActive = true
            changeIndex += 1
        }

        if changeIndex == 0 {
            stack.addArrangedSubview(NSTextField(labelWithString: NSLocalizedString("No differences.", comment: "Diff sheet.")))
        }
    }

    private static func attributedLines(before: [String], old: [String], new: [String], after: [String]) -> NSAttributedString {
        let font = NSFont.monospacedSystemFont(ofSize: 12, weight: .regular)
        let paragraph = NSMutableParagraphStyle()
        paragraph.lineBreakMode = .byWordWrapping
        func lines(_ texts: [String], prefix: String, background: NSColor?, color: NSColor) -> NSAttributedString {
            let result = NSMutableAttributedString()
            for text in texts {
                var attributes: [NSAttributedString.Key: Any] = [
                    .font: font, .foregroundColor: color, .paragraphStyle: paragraph,
                ]
                if let background { attributes[.backgroundColor] = background }
                result.append(NSAttributedString(string: prefix + text + "\n", attributes: attributes))
            }
            return result
        }
        let result = NSMutableAttributedString()
        result.append(lines(before, prefix: "  ", background: nil, color: .secondaryLabelColor))
        result.append(lines(old, prefix: "- ", background: NSColor.systemRed.withAlphaComponent(0.18), color: .labelColor))
        result.append(lines(new, prefix: "+ ", background: NSColor.systemGreen.withAlphaComponent(0.18), color: .labelColor))
        result.append(lines(after, prefix: "  ", background: nil, color: .secondaryLabelColor))
        // Drop the final newline.
        if result.length > 0 { result.deleteCharacters(in: NSRange(location: result.length - 1, length: 1)) }
        return result
    }
}

/// Lets the stack of changes start at the top of the scroll view.
private final class FlippedView: NSView {
    override var isFlipped: Bool { true }
}

/// One change in the list: a rounded box whose colours follow light/dark appearance (a layer's
/// colour is fixed when it is set, so it is set again whenever the appearance changes).
private final class ChangeBlockView: NSStackView {
    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        configureLayer()
    }

    convenience init(views: [NSView]) {
        self.init(frame: .zero)
        views.forEach { addArrangedSubview($0) }
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        configureLayer()
    }

    private func configureLayer() {
        wantsLayer = true
        layer?.cornerRadius = 6
        layer?.borderWidth = 1
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        effectiveAppearance.performAsCurrentDrawingAppearance {
            layer?.backgroundColor = NSColor.controlBackgroundColor.cgColor
            layer?.borderColor = NSColor.separatorColor.cgColor
        }
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        viewDidChangeEffectiveAppearance()
    }
}
