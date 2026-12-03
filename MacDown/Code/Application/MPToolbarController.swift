//
//  MPToolbarController.swift
//  MacDown
//
//  Swift port of MPToolbarController.{h,m}. Exposed to Objective-C unchanged; instantiated
//  from MPDocument.xib by class name.
//

import AppKit

private let itemWidth: CGFloat = 37

@objc(MPToolbarController)
@MainActor
class MPToolbarController: NSObject, NSToolbarDelegate {

    @IBOutlet weak var document: MPDocument?

    private var toolbarItems: [NSToolbarItem] = []
    private var toolbarItemIdentifiers: [String] = []

    /// Map toolbar item identifier to it's NSToolbarItem or NSToolbarItemGroup object
    private var toolbarItemIdentifierObjectDictionary: [String: NSToolbarItem] = [:]

    override init() {
        super.init()

        setupToolbarItems()
    }

    // MARK: - Private

    // The selectors below belong to MPDocument, which does not declare them in its header.
    private func setupToolbarItems() {
        // Set up layout drop down alternatives. title will be set in validateUserInterfaceItem:
        let toggleEditorMenuItem = NSMenuItem(title: "", action: Selector(("toggleEditorPane:")), keyEquivalent: "e")
        let togglePreviewMenuItem = NSMenuItem(title: "", action: Selector(("togglePreviewPane:")), keyEquivalent: "p")

        // Set up all available toolbar items
        toolbarItems = [
            toolbarItemGroup(withIdentifier: "indent-group", separated: true, label: NSLocalizedString("Shift Left/Right", comment: ""), items: [
                toolbarItem(withIdentifier: "shift-left", label: NSLocalizedString("Shift Left", comment: "Shift text to the left toolbar button"), icon: "ToolbarIconShiftLeft", action: Selector(("unindent:"))),
                toolbarItem(withIdentifier: "shift-right", label: NSLocalizedString("Shift Right", comment: "Shift text to the right toolbar button"), icon: "ToolbarIconShiftRight", action: Selector(("indent:"))),
            ]),
            toolbarItemGroup(withIdentifier: "text-formatting-group", separated: false, label: NSLocalizedString("Text Styles", comment: ""), items: [
                toolbarItem(withIdentifier: "bold", label: NSLocalizedString("Strong", comment: "Strong toolbar button"), icon: "ToolbarIconBold", action: Selector(("toggleStrong:"))),
                toolbarItem(withIdentifier: "italic", label: NSLocalizedString("Emphasize", comment: "Emphasize toolbar button"), icon: "ToolbarIconItalic", action: Selector(("toggleEmphasis:"))),
                toolbarItem(withIdentifier: "underline", label: NSLocalizedString("Underline", comment: "Underline toolbar button"), icon: "ToolbarIconUnderlined", action: Selector(("toggleUnderline:"))),
            ]),
            toolbarItemGroup(withIdentifier: "heading-group", separated: false, label: NSLocalizedString("Headings", comment: ""), items: [
                toolbarItem(withIdentifier: "heading1", label: NSLocalizedString("Heading 1", comment: "Heading 1 toolbar button"), icon: "ToolbarIconHeading1", action: Selector(("convertToH1:"))),
                toolbarItem(withIdentifier: "heading2", label: NSLocalizedString("Heading 2", comment: "Heading 2 toolbar button"), icon: "ToolbarIconHeading2", action: Selector(("convertToH2:"))),
                toolbarItem(withIdentifier: "heading3", label: NSLocalizedString("Heading 3", comment: "Heading 3 toolbar button"), icon: "ToolbarIconHeading3", action: Selector(("convertToH3:"))),
            ]),
            toolbarItemGroup(withIdentifier: "list-group", separated: true, label: NSLocalizedString("Ordered/Unordered List", comment: ""), items: [
                toolbarItem(withIdentifier: "unordered-list", label: NSLocalizedString("Unordered List", comment: "Unordered list toolbar button"), icon: "ToolbarIconUnorderedList", action: Selector(("toggleUnorderedList:"))),
                toolbarItem(withIdentifier: "ordered-list", label: NSLocalizedString("Ordered List", comment: "Ordered list toolbar button"), icon: "ToolbarIconOrderedList", action: Selector(("toggleOrderedList:"))),
            ]),
            toolbarItem(withIdentifier: "blockquote", label: NSLocalizedString("Blockquote", comment: "Blockquote toolbar button"), icon: "ToolbarIconBlockquote", action: Selector(("toggleBlockquote:"))),
            toolbarItem(withIdentifier: "code", label: NSLocalizedString("Inline Code", comment: "Inline code toolbar button"), icon: "ToolbarIconInlineCode", action: Selector(("toggleInlineCode:"))),
            toolbarItem(withIdentifier: "link", label: NSLocalizedString("Link", comment: "Link toolbar button"), icon: "ToolbarIconLink", action: Selector(("toggleLink:"))),
            toolbarItem(withIdentifier: "image", label: NSLocalizedString("Image", comment: "Image toolbar button"), icon: "ToolbarIconImage", action: Selector(("toggleImage:"))),
            toolbarItem(withIdentifier: "copy-html", label: NSLocalizedString("Copy HTML", comment: "Copy HTML toolbar button"), icon: "ToolbarIconCopyHTML", action: Selector(("copyHtml:"))),
            toolbarItem(withIdentifier: "comment", label: NSLocalizedString("Comment", comment: "Comment toolbar button"), icon: "ToolbarIconComment", action: Selector(("toggleComment:"))),
            toolbarItem(withIdentifier: "highlight", label: NSLocalizedString("Highlight", comment: "Highlight toolbar button"), icon: "ToolbarIconHighlight", action: Selector(("toggleHighlight:"))),
            toolbarItem(withIdentifier: "strikethrough", label: NSLocalizedString("Strikethrough", comment: "Strikethrough toolbar button"), icon: "ToolbarIconStrikethrough", action: Selector(("toggleStrikethrough:"))),
            toolbarItemDropDown(withIdentifier: "layout", label: NSLocalizedString("Layout", comment: "Layout toolbar button"), icon: "ToolbarIconEditorAndPreview", menuItems: [
                toggleEditorMenuItem, togglePreviewMenuItem,
            ]),
        ]

        toolbarItemIdentifiers = toolbarItemIdentifiers(fromItemsArray: toolbarItems)
    }

    /// Returns an array with all item identifiers for the toolbar items in the passed in _toolbarItemsArray_.
    private func toolbarItemIdentifiers(fromItemsArray toolbarItemsArray: [NSToolbarItem]) -> [String] {
        var orderedIdentifiers: [String] = []

        // The Objective-C original walks its own toolbarItems here, not the argument.
        for item in self.toolbarItems {
            orderedIdentifiers.append(item.itemIdentifier.rawValue)
        }

        return orderedIdentifiers
    }

    @objc(selectedToolbarItemGroupItem:)
    func selectedToolbarItemGroupItem(_ sender: NSSegmentedControl) {
        let selectedIndex = sender.selectedSegment

        let selectedGroup = toolbarItemIdentifierObjectDictionary[sender.identifier?.rawValue ?? ""] as? NSToolbarItemGroup
        let selectedItem = selectedGroup?.subitems[selectedIndex]

        // Invoke the toolbar item's action
        if let document, let action = selectedItem?.action {
            _ = document.perform(action)
        }
    }

    // MARK: - NSToolbarDelegate

    func toolbarDefaultItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] {
        // From toolbar item dictionary(setupToolbarItems)
        let orderedToolbarItemIdentifiers = toolbarItemIdentifiers(fromItemsArray: toolbarItems)

        // Mixed identifiers from dictionary and space at below specified indices
        var defaultItemIdentifiers: [NSToolbarItem.Identifier] = []

        // Add space after the specified toolbar item indices
        let spaceAfterIndices: [Int] = []   // No space in the default set
        let spaceAfterIndicesCount = 0
        let flexibleSpaceAfterIndices = [2, 3, 5, 7, 11]
        let flexibleSpaceAfterIndicesCount = flexibleSpaceAfterIndices.count
        var i = 0
        var j = 0
        var k = 0

        for itemIdentifier in orderedToolbarItemIdentifiers {
            // exclude some toolbar items from the default toolbar
            if itemIdentifier == "comment"
                || itemIdentifier == "highlight"
                || itemIdentifier == "strikethrough" {
                // do nothing here
            } else {
                defaultItemIdentifiers.append(NSToolbarItem.Identifier(itemIdentifier))
            }

            if j < spaceAfterIndicesCount && i == spaceAfterIndices[j] {
                defaultItemIdentifiers.append(.space)
                j += 1
            }

            if k < flexibleSpaceAfterIndicesCount && i == flexibleSpaceAfterIndices[k] {
                defaultItemIdentifiers.append(.flexibleSpace)
                k += 1
            }

            i += 1
        }

        return defaultItemIdentifiers
    }

    func toolbarAllowedItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] {
        return toolbarItemIdentifiers.map { NSToolbarItem.Identifier($0) }
    }

    func toolbarSelectableItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] {
        return toolbarAllowedItemIdentifiers(toolbar)
    }

    func toolbar(_ toolbar: NSToolbar, itemForItemIdentifier itemIdentifier: NSToolbarItem.Identifier, willBeInsertedIntoToolbar flag: Bool) -> NSToolbarItem? {
        var item: NSToolbarItem?

        for currentItem in toolbarItems {
            if currentItem.itemIdentifier.rawValue == itemIdentifier.rawValue {
                item = currentItem
                break
            }
        }

        return item
    }

    // MARK: - Toolbar item factory methods

    /// Factory method for creating and configuring a NSToolbarItemGroup object.
    private func toolbarItemGroup(withIdentifier itemIdentifier: String, separated: Bool, label: String, items: [NSToolbarItem]) -> NSToolbarItemGroup {
        let itemGroup = NSToolbarItemGroup(itemIdentifier: NSToolbarItem.Identifier(itemIdentifier))
        itemGroup.subitems = items
        itemGroup.label = label
        itemGroup.paletteLabel = label

        let itemGroupWidth = itemWidth * CGFloat(items.count)

        let segmentedControl = NSSegmentedControl()
        segmentedControl.identifier = NSUserInterfaceItemIdentifier(itemIdentifier)
        segmentedControl.segmentStyle = separated ? .separated : .texturedRounded
        segmentedControl.trackingMode = .momentary
        segmentedControl.segmentCount = items.count
        segmentedControl.target = self
        segmentedControl.action = #selector(selectedToolbarItemGroupItem(_:))

        var segmentIndex = 0

        for subItem in items {
            segmentedControl.setImage(subItem.image, forSegment: segmentIndex)
            segmentedControl.setImageScaling(.scaleProportionallyDown, forSegment: segmentIndex)
            segmentedControl.setWidth(itemWidth - 4, forSegment: segmentIndex)
            segmentedControl.setToolTip(subItem.label, forSegment: segmentIndex)

            segmentIndex += 1
        }

        itemGroup.maxSize = NSSize(width: itemGroupWidth, height: 25)
        itemGroup.view = segmentedControl

        toolbarItemIdentifierObjectDictionary[itemIdentifier] = itemGroup

        return itemGroup
    }

    /// Factory method for creating and configuring a NSToolbarItem object.
    private func toolbarItem(withIdentifier itemIdentifier: String, label: String, icon iconImageName: String, action: Selector) -> NSToolbarItem {
        let toolbarItem = NSToolbarItem(itemIdentifier: NSToolbarItem.Identifier(itemIdentifier))
        toolbarItem.label = label
        toolbarItem.paletteLabel = label
        toolbarItem.toolTip = label

        let itemImage = NSImage(named: iconImageName)
        itemImage?.isTemplate = true
        itemImage?.size = CGSize(width: 19, height: 19)
        let itemButton = NSButton(frame: NSRect(x: 0, y: 0, width: itemWidth, height: 27))
        itemButton.image = itemImage
        itemButton.imageScaling = .scaleProportionallyDown
        itemButton.bezelStyle = .texturedRounded
        itemButton.focusRingType = .default
        itemButton.target = self.document
        itemButton.action = action

        toolbarItem.view = itemButton

        toolbarItemIdentifierObjectDictionary[itemIdentifier] = toolbarItem

        return toolbarItem
    }

    /// Factory method for creating and configuring a NSToolbarItem object with a NSPopupButton holding menu options as passed in the menuItems parameter.
    private func toolbarItemDropDown(withIdentifier itemIdentifier: String, label: String, icon iconImageName: String, menuItems: [NSMenuItem]) -> NSToolbarItem {
        let toolbarItem = NSToolbarItem(itemIdentifier: NSToolbarItem.Identifier(itemIdentifier))
        toolbarItem.label = label
        toolbarItem.paletteLabel = label
        toolbarItem.toolTip = label

        let itemImage = NSImage(named: iconImageName)
        itemImage?.isTemplate = true
        itemImage?.size = CGSize(width: 19, height: 19)

        let popupButton = NSPopUpButton(frame: NSRect(x: 0, y: 0, width: 42, height: 27), pullsDown: true)
        popupButton.bezelStyle = .texturedRounded
        popupButton.focusRingType = .default
        //popupButton.imageScaling = NSImageScaleProportionallyDown;

        // First item's image is displayed as button image, therefor we need a dummy with the icon
        popupButton.addItem(withTitle: "")
        popupButton.lastItem?.image = itemImage

        for menuItem in menuItems {
            popupButton.addItem(withTitle: menuItem.title)
            popupButton.lastItem?.target = self.document
            popupButton.lastItem?.action = menuItem.action
        }

        toolbarItem.view = popupButton

        toolbarItemIdentifierObjectDictionary[itemIdentifier] = toolbarItem

        return toolbarItem
    }
}
