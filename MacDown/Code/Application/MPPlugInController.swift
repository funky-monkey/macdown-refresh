//
//  MPPlugInController.swift
//  MacDown
//
//  Swift port of MPPlugInController.{h,m}. Referenced by class name from MainMenu.xib.
//

import Cocoa

@objc(MPPlugInController)
final class MPPlugInController: NSObject, NSMenuDelegate {
    @IBOutlet weak var documentController: NSDocumentController?

    override init() {
        super.init()

        DispatchQueue.global(qos: .background).async {
            for plugin in MPPlugInController.buildPlugIns() {
                plugin.plugInDidInitialize()
            }
        }
    }

    // MARK: - NSMenuDelegate

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        for plugin in MPPlugInController.buildPlugIns() {
            let item = menu.addItem(withTitle: plugin.name ?? "", action: #selector(invokePlugIn(_:)),
                                    keyEquivalent: "")
            item.target = self
            item.representedObject = plugin
        }
    }

    // MARK: - Private

    @objc private func invokePlugIn(_ item: NSMenuItem) {
        guard let plugin = item.representedObject as? MPPlugIn else { return }
        if !plugin.run(item) {
            NSLog("Failed to run plugin %@", plugin.name ?? "(null)")
        }
    }

    private class func buildPlugIns() -> [MPPlugIn] {
        let paths = MPListEntriesForDirectory(kMPPlugInsDirectoryName as NSString, nil) as? [String] ?? []
        var plugins: [MPPlugIn] = []
        for path in paths {
            if !(path as NSString).hasExtension(kMPPlugInFileExtension) {
                continue
            }
            guard let plugin = MPPlugIn(bundle: Bundle(path: path)) else { continue }
            plugins.append(plugin)
        }
        return plugins
    }
}
